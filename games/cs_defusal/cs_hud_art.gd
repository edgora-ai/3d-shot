class_name CSHudArt
extends RefCounted
## Layer 3 Esports Vector-Silhouette Iconography, Baked Stylized Architectural Blueprint Radar,
## Keycap Badges & Stylized Biome Map Thumbnails for CS 5v5 Tactical HUD.

const CT_BLUE := Color("4ec8ff")
const T_AMBER := Color("ff9c48")
const INK := Color("071522")
const MILK := Color("edf5ff")
const GOLD := Color("ffcf48")
const CRIMSON := Color("ff4842")
const MINT := Color("5ef6b8")

static var _radar_cache := {} # map_id -> ImageTexture


static func clear_caches() -> void:
	_radar_cache.clear()


static func weapon_id_from_label(lbl: String) -> String:
	var s := lbl.to_lower()
	if "ak" in s: return "ak47"
	if "m4" in s: return "m4a1"
	if "awp" in s or "狙" in s: return "awp"
	if "famas" in s: return "famas"
	if "galil" in s: return "galil"
	if "mp9" in s or "微冲" in s: return "mp9"
	if "deagle" in s or "沙鹰" in s: return "deagle"
	if "usp" in s: return "usp"
	if "glock" in s: return "glock"
	if "刀" in s or "匕首" in s or "knife" in s: return "knife"
	if "雷" in s or "he" in s: return "he"
	if "火" in s or "燃" in s or "molo" in s: return "molo"
	if "c4" in s or "炸弹" in s: return "c4"
	return "m4a1"


static func _poly_in(rect: Rect2, pts: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in pts:
		var v: Vector2 = p
		out.append(Vector2(rect.position.x + v.x * rect.size.x, rect.position.y + v.y * rect.size.y))
	return out


static func _fill_poly(hud: Control, rect: Rect2, pts: Array, col: Color) -> void:
	hud.draw_colored_polygon(_poly_in(rect, pts), col)


static func _stroke_line(hud: Control, rect: Rect2, a: Vector2, b: Vector2, col: Color, w := 1.6) -> void:
	var pa := Vector2(rect.position.x + a.x * rect.size.x, rect.position.y + a.y * rect.size.y)
	var pb := Vector2(rect.position.x + b.x * rect.size.x, rect.position.y + b.y * rect.size.y)
	hud.draw_line(pa, pb, col, w, true)


static func draw_weapon_icon(hud: Control, id: String, rect: Rect2, col: Color) -> void:
	## Crisp CS2-style polygonal vector silhouettes for every weapon, grenade, armor & objective kit!
	var r := rect.grow(-2.0)
	var dim := Color(col, col.a * 0.72)
	var hi := Color(col.lightened(0.18), col.a)
	match id:
		"ak47":
			# Buttstock + receiver + handguard + gas tube + barrel + front sight
			_fill_poly(hud, r, [
				Vector2(0.02, 0.44), Vector2(0.24, 0.34), Vector2(0.70, 0.34), Vector2(0.72, 0.24),
				Vector2(0.76, 0.24), Vector2(0.78, 0.34), Vector2(0.96, 0.35), Vector2(0.96, 0.42),
				Vector2(0.75, 0.42), Vector2(0.70, 0.49), Vector2(0.26, 0.50), Vector2(0.02, 0.64),
			], col)
			# Iconic curved banana magazine + pistol grip
			_fill_poly(hud, r, [
				Vector2(0.46, 0.48), Vector2(0.56, 0.48), Vector2(0.62, 0.86), Vector2(0.52, 0.88),
			], hi)
			_fill_poly(hud, r, [
				Vector2(0.28, 0.49), Vector2(0.36, 0.49), Vector2(0.31, 0.78), Vector2(0.24, 0.76),
			], dim)
		"m4a1":
			# Tactical stock + flat-top receiver + holo optic + rail + long cylindrical suppressor
			_fill_poly(hud, r, [
				Vector2(0.02, 0.34), Vector2(0.18, 0.36), Vector2(0.62, 0.36), Vector2(0.64, 0.33),
				Vector2(0.98, 0.33), Vector2(0.98, 0.44), Vector2(0.64, 0.44), Vector2(0.62, 0.48),
				Vector2(0.22, 0.48), Vector2(0.02, 0.62),
			], col)
			# Top holo optic hood + straight STANAG mag + grip
			_fill_poly(hud, r, [Vector2(0.30, 0.22), Vector2(0.46, 0.22), Vector2(0.48, 0.36), Vector2(0.28, 0.36)], hi)
			_fill_poly(hud, r, [Vector2(0.46, 0.47), Vector2(0.55, 0.47), Vector2(0.57, 0.82), Vector2(0.48, 0.82)], hi)
			_fill_poly(hud, r, [Vector2(0.27, 0.48), Vector2(0.34, 0.48), Vector2(0.30, 0.76), Vector2(0.23, 0.74)], dim)
		"awp":
			# Long match barrel + muzzle brake + heavy green chassis + thumbhole stock + prominent scope
			_fill_poly(hud, r, [
				Vector2(0.02, 0.40), Vector2(0.56, 0.38), Vector2(0.92, 0.38), Vector2(0.94, 0.34),
				Vector2(0.99, 0.34), Vector2(0.99, 0.45), Vector2(0.93, 0.45), Vector2(0.92, 0.43),
				Vector2(0.60, 0.45), Vector2(0.52, 0.56), Vector2(0.24, 0.56), Vector2(0.02, 0.68),
			], col)
			# Prominent high-power sniper scope tube & rings
			_fill_poly(hud, r, [
				Vector2(0.24, 0.16), Vector2(0.58, 0.14), Vector2(0.64, 0.12), Vector2(0.64, 0.29),
				Vector2(0.58, 0.27), Vector2(0.24, 0.27),
			], hi)
			_stroke_line(hud, r, Vector2(0.34, 0.27), Vector2(0.34, 0.39), col, 2.2)
			_stroke_line(hud, r, Vector2(0.48, 0.27), Vector2(0.48, 0.39), col, 2.2)
			_fill_poly(hud, r, [Vector2(0.44, 0.54), Vector2(0.54, 0.54), Vector2(0.55, 0.76), Vector2(0.45, 0.76)], dim)
		"famas":
			# Iconic French bullpup carry-handle profile + rear mag behind grip
			_fill_poly(hud, r, [
				Vector2(0.06, 0.34), Vector2(0.74, 0.34), Vector2(0.94, 0.38), Vector2(0.94, 0.44),
				Vector2(0.74, 0.46), Vector2(0.68, 0.56), Vector2(0.06, 0.60),
			], col)
			_fill_poly(hud, r, [
				Vector2(0.16, 0.16), Vector2(0.66, 0.16), Vector2(0.70, 0.34), Vector2(0.62, 0.34),
				Vector2(0.60, 0.23), Vector2(0.22, 0.23), Vector2(0.20, 0.34), Vector2(0.14, 0.34),
			], hi)
			_fill_poly(hud, r, [Vector2(0.16, 0.58), Vector2(0.26, 0.58), Vector2(0.25, 0.86), Vector2(0.15, 0.86)], hi)
			_fill_poly(hud, r, [Vector2(0.46, 0.54), Vector2(0.54, 0.54), Vector2(0.50, 0.82), Vector2(0.43, 0.80)], dim)
		"galil":
			# Folding skeleton stock + heavy handguard + 35-rd steel magazine
			_fill_poly(hud, r, [
				Vector2(0.04, 0.36), Vector2(0.24, 0.36), Vector2(0.24, 0.32), Vector2(0.74, 0.32),
				Vector2(0.95, 0.36), Vector2(0.95, 0.43), Vector2(0.74, 0.46), Vector2(0.24, 0.52),
				Vector2(0.04, 0.58), Vector2(0.04, 0.52), Vector2(0.20, 0.48), Vector2(0.20, 0.42), Vector2(0.04, 0.42),
			], col)
			_fill_poly(hud, r, [Vector2(0.48, 0.48), Vector2(0.58, 0.48), Vector2(0.63, 0.86), Vector2(0.53, 0.87)], hi)
			_fill_poly(hud, r, [Vector2(0.30, 0.50), Vector2(0.37, 0.50), Vector2(0.33, 0.78), Vector2(0.26, 0.76)], dim)
		"mp9":
			# Compact tactical machine pistol + extended stick mag + front angled grip
			_fill_poly(hud, r, [
				Vector2(0.12, 0.28), Vector2(0.74, 0.28), Vector2(0.90, 0.34), Vector2(0.90, 0.44),
				Vector2(0.74, 0.48), Vector2(0.24, 0.48), Vector2(0.12, 0.44),
			], col)
			_fill_poly(hud, r, [Vector2(0.32, 0.48), Vector2(0.42, 0.48), Vector2(0.38, 0.90), Vector2(0.28, 0.90)], hi)
			_fill_poly(hud, r, [Vector2(0.58, 0.46), Vector2(0.66, 0.46), Vector2(0.68, 0.68), Vector2(0.60, 0.68)], dim)
		"deagle":
			# Chunky triangular Desert Eagle slide + beefy grip
			_fill_poly(hud, r, [
				Vector2(0.18, 0.20), Vector2(0.84, 0.20), Vector2(0.88, 0.34), Vector2(0.82, 0.44),
				Vector2(0.44, 0.46), Vector2(0.36, 0.86), Vector2(0.16, 0.86), Vector2(0.24, 0.46), Vector2(0.16, 0.38),
			], col)
			_stroke_line(hud, r, Vector2(0.26, 0.32), Vector2(0.76, 0.32), INK, 1.5)
		"usp":
			# Sleek pistol with prominent elongated cylindrical suppressor
			_fill_poly(hud, r, [
				Vector2(0.12, 0.24), Vector2(0.56, 0.24), Vector2(0.58, 0.27), Vector2(0.94, 0.27),
				Vector2(0.94, 0.40), Vector2(0.58, 0.40), Vector2(0.54, 0.46), Vector2(0.34, 0.48),
				Vector2(0.26, 0.86), Vector2(0.10, 0.86), Vector2(0.16, 0.48), Vector2(0.10, 0.38),
			], col)
		"glock":
			# Classic boxy polymer pistol silhouette
			_fill_poly(hud, r, [
				Vector2(0.20, 0.22), Vector2(0.82, 0.22), Vector2(0.82, 0.42), Vector2(0.48, 0.44),
				Vector2(0.36, 0.86), Vector2(0.18, 0.86), Vector2(0.26, 0.46), Vector2(0.20, 0.42),
			], col)
		"knife":
			# Curved tactical combat blade + hilt guard + pommel
			_fill_poly(hud, r, [
				Vector2(0.08, 0.62), Vector2(0.34, 0.48), Vector2(0.40, 0.36), Vector2(0.46, 0.44),
				Vector2(0.92, 0.24), Vector2(0.82, 0.46), Vector2(0.46, 0.58), Vector2(0.38, 0.64),
				Vector2(0.14, 0.76),
			], col)
		"smoke":
			# Cylindrical smoke canister + spoon + top pull ring
			_fill_poly(hud, r, [Vector2(0.34, 0.26), Vector2(0.66, 0.26), Vector2(0.66, 0.88), Vector2(0.34, 0.88)], col)
			_fill_poly(hud, r, [Vector2(0.40, 0.14), Vector2(0.60, 0.14), Vector2(0.60, 0.26), Vector2(0.40, 0.26)], hi)
			hud.draw_arc(Vector2(r.position.x + r.size.x * 0.67, r.position.y + r.size.y * 0.20), minf(r.size.x, r.size.y) * 0.10, 0.0, TAU, 12, hi, 1.4, true)
			_stroke_line(hud, r, Vector2(0.34, 0.52), Vector2(0.66, 0.52), INK, 2.0)
		"flash":
			# Stun grenade canister with vented waist + top pin
			_fill_poly(hud, r, [Vector2(0.36, 0.24), Vector2(0.64, 0.24), Vector2(0.64, 0.88), Vector2(0.36, 0.88)], col)
			_fill_poly(hud, r, [Vector2(0.42, 0.12), Vector2(0.58, 0.12), Vector2(0.58, 0.24), Vector2(0.42, 0.24)], hi)
			for gy in [0.42, 0.56, 0.70]:
				_stroke_line(hud, r, Vector2(0.38, float(gy)), Vector2(0.62, float(gy)), INK, 1.4)
		"he":
			# Ovoid frag grenade body + lever spoon
			var ctr := Vector2(r.position.x + r.size.x * 0.50, r.position.y + r.size.y * 0.58)
			var rad := minf(r.size.x, r.size.y) * 0.30
			hud.draw_circle(ctr, rad, col)
			_fill_poly(hud, r, [Vector2(0.42, 0.14), Vector2(0.58, 0.14), Vector2(0.58, 0.30), Vector2(0.42, 0.30)], hi)
			_stroke_line(hud, r, Vector2(0.58, 0.18), Vector2(0.74, 0.56), hi, 1.8)
		"molo", "molotov", "incendiary":
			# Bottle body + tapered neck + rising flame silhouette
			_fill_poly(hud, r, [
				Vector2(0.36, 0.44), Vector2(0.44, 0.28), Vector2(0.56, 0.28), Vector2(0.64, 0.44),
				Vector2(0.64, 0.88), Vector2(0.36, 0.88),
			], col)
			_fill_poly(hud, r, [
				Vector2(0.50, 0.06), Vector2(0.62, 0.22), Vector2(0.54, 0.28), Vector2(0.46, 0.28), Vector2(0.38, 0.20),
			], Color("ff8e36", col.a))
		"kevlar":
			# Ballistic vest shield silhouette
			_fill_poly(hud, r, [
				Vector2(0.24, 0.14), Vector2(0.38, 0.14), Vector2(0.44, 0.28), Vector2(0.56, 0.28),
				Vector2(0.62, 0.14), Vector2(0.76, 0.14), Vector2(0.84, 0.42), Vector2(0.80, 0.86),
				Vector2(0.20, 0.86), Vector2(0.16, 0.42),
			], col)
		"kevlar_helmet":
			# Tactical vest + helmet duo silhouette
			_fill_poly(hud, r, [
				Vector2(0.10, 0.34), Vector2(0.22, 0.34), Vector2(0.26, 0.44), Vector2(0.36, 0.44),
				Vector2(0.40, 0.34), Vector2(0.52, 0.34), Vector2(0.56, 0.88), Vector2(0.06, 0.88),
			], col)
			_fill_poly(hud, r, [
				Vector2(0.56, 0.50), Vector2(0.60, 0.24), Vector2(0.76, 0.18), Vector2(0.92, 0.28),
				Vector2(0.94, 0.52), Vector2(0.76, 0.52), Vector2(0.70, 0.62), Vector2(0.56, 0.60),
			], hi)
		"defuse_kit":
			# Wire-cutter pliers silhouette
			_stroke_line(hud, r, Vector2(0.24, 0.84), Vector2(0.64, 0.26), col, 3.0)
			_stroke_line(hud, r, Vector2(0.76, 0.84), Vector2(0.36, 0.26), col, 3.0)
			hud.draw_circle(Vector2(r.position.x + r.size.x * 0.50, r.position.y + r.size.y * 0.48), minf(r.size.x, r.size.y) * 0.11, hi)
		"c4":
			# Rectangular C4 explosive pack + keypad + red LED
			_fill_poly(hud, r, [Vector2(0.18, 0.22), Vector2(0.82, 0.22), Vector2(0.82, 0.80), Vector2(0.18, 0.80)], col)
			hud.draw_rect(Rect2(r.position + Vector2(r.size.x * 0.26, r.size.y * 0.32), Vector2(r.size.x * 0.24, r.size.y * 0.16)), INK)
			hud.draw_circle(Vector2(r.position.x + r.size.x * 0.68, r.position.y + r.size.y * 0.38), 2.8, CRIMSON)
		"__quick__":
			# Crisp quick-buy lightning bolt emblem
			_fill_poly(hud, r, [
				Vector2(0.58, 0.10), Vector2(0.26, 0.54), Vector2(0.48, 0.54),
				Vector2(0.42, 0.90), Vector2(0.74, 0.46), Vector2(0.52, 0.46),
			], GOLD)
		_:
			_fill_poly(hud, r, [Vector2(0.15, 0.35), Vector2(0.85, 0.35), Vector2(0.85, 0.65), Vector2(0.15, 0.65)], col)


static func draw_killfeed_icons(hud: Control, right_x: float, center_y: float, is_hs: bool, is_wb: bool, hs_col: Color) -> float:
	## Draws authentic CS2 vector Headshot Target & Wallbang Pierce icons right-aligned; returns total width consumed.
	var used := 0.0
	if is_hs:
		var cx := right_x - 10.0 - used
		var p := Vector2(cx, center_y)
		hud.draw_arc(p, 6.2, 0.0, TAU, 16, hs_col, 1.5, true)
		hud.draw_line(p + Vector2(-8.5, 0), p + Vector2(-3.2, 0), hs_col, 1.4)
		hud.draw_line(p + Vector2( 3.2, 0), p + Vector2( 8.5, 0), hs_col, 1.4)
		hud.draw_line(p + Vector2(0, -8.5), p + Vector2(0, -3.2), hs_col, 1.4)
		hud.draw_line(p + Vector2(0,  3.2), p + Vector2(0,  8.5), hs_col, 1.4)
		hud.draw_circle(p, 1.8, GOLD)
		used += 22.0
	if is_wb:
		var wx := right_x - 10.0 - used
		var p := Vector2(wx, center_y)
		# Slanted masonry wall slab + piercing bullet streak
		hud.draw_rect(Rect2(p.x - 2.0, p.y - 7.0, 4.0, 14.0), Color(MILK, 0.85))
		hud.draw_line(p + Vector2(-8.0, 0.0), p + Vector2(8.0, 0.0), GOLD, 1.8, true)
		hud.draw_line(p + Vector2(4.0, -3.2), p + Vector2(8.0, 0.0), GOLD, 1.6, true)
		hud.draw_line(p + Vector2(4.0,  3.2), p + Vector2(8.0, 0.0), GOLD, 1.6, true)
		used += 22.0
	return used


static func draw_keycap(hud: Control, pos: Vector2, label: String, accent: Color, font: Font) -> float:
	## Draws a tactile esports keycap badge (e.g. [E], [B], [F3]); returns width consumed.
	var tw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	var kw := maxf(22.0, tw + 12.0)
	var r := Rect2(pos.x, pos.y - 11.0, kw, 21.0)
	hud.draw_rect(Rect2(r.position + Vector2(0.0, 2.0), r.size), Color(0.01, 0.03, 0.06, 0.92))
	hud.draw_rect(r, Color(0.10, 0.18, 0.26, 0.96))
	hud.draw_rect(r, Color(accent, 0.85), false, 1.3)
	hud.text(label, Vector2(r.get_center().x, r.position.y + 15.0), 12, accent, 1, font, 0)
	return kw + 6.0


static func draw_stylized_radar(hud: Control, cs: CSMatchState, box: Rect2, ui: Font) -> void:
	## Renders cached 172x172 Stylized Top-Down Architectural Blueprint Radar (elevation shading, crisp walls,
	## hatched bombsites, stair treads & subtle coordinate grid — 1 draw call for static terrain!).
	var map_id := cs.current_map_id
	if not _radar_cache.has(map_id):
		_radar_cache[map_id] = _bake_radar_texture(cs.map_data, 172)
	var tex: ImageTexture = _radar_cache[map_id]
	hud.draw_texture_rect(tex, box, false)
	hud.draw_rect(box, Color(CT_BLUE, 0.65), false, 1.5)
	# Subtle crisp corner brackets around radar bezel
	var cl := 10.0
	for sx_v in [0.0, 1.0]:
		var sx := float(sx_v)
		for sy_v in [0.0, 1.0]:
			var sy := float(sy_v)
			var cx := box.position.x + sx * box.size.x
			var cy := box.position.y + sy * box.size.y
			var dx := cl if sx < 0.5 else -cl
			var dy := cl if sy < 0.5 else -cl
			hud.draw_line(Vector2(cx, cy), Vector2(cx + dx, cy), GOLD, 2.0)
			hud.draw_line(Vector2(cx, cy), Vector2(cx, cy + dy), GOLD, 2.0)
	var m_center := box.get_center()
	var scale_m := 1.60
	var p_a := m_center + Vector2(cs.map_data.get("site_a", CSMapBuilder.SITE_A)) * scale_m
	var p_b := m_center + Vector2(cs.map_data.get("site_b", CSMapBuilder.SITE_B)) * scale_m
	hud.text("A", p_a + Vector2(0, 5), 14, CRIMSON, 1, ui, 1)
	hud.text("B", p_b + Vector2(0, 5), 14, T_AMBER, 1, ui, 1)


static func _bake_radar_texture(map_data: Dictionary, res: int) -> ImageTexture:
	var img := Image.create(res, res, false, Image.FORMAT_RGBA8)
	var bg := Color(0.045, 0.082, 0.122, 0.94)
	var grid_c := Color(0.09, 0.15, 0.21, 1.0)
	var floor_c := Color(0.16, 0.24, 0.31, 1.0)
	var high_c := Color(0.24, 0.34, 0.43, 1.0)
	var pit_c := Color(0.10, 0.15, 0.20, 1.0)
	var wall_fill := Color(0.055, 0.090, 0.132, 1.0)
	var wall_edge := Color(0.46, 0.62, 0.74, 1.0)
	var cover_fill := Color(0.46, 0.38, 0.29, 1.0)
	var cover_edge := Color(0.76, 0.65, 0.50, 1.0)
	var scale_m := float(res) / 107.5
	var cx := float(res) * 0.5
	var cy := float(res) * 0.5

	img.fill(bg)
	# Subtle tactical 10m blueprint coordinate grid
	for g in range(-40, 45, 10):
		var gx := int(roundf(cx + float(g) * scale_m))
		var gy := int(roundf(cy + float(g) * scale_m))
		if gx >= 0 and gx < res:
			for y in res: img.set_pixel(gx, y, grid_c)
		if gy >= 0 and gy < res:
			for x in res: img.set_pixel(x, gy, grid_c)

	# Walkable arena footprint
	_img_fill_rect(img, cx - 46.0 * scale_m, cy - 44.0 * scale_m, 92.0 * scale_m, 88.0 * scale_m, floor_c)

	# Depressed pits (darker slate blue)
	for pit_v in map_data.get("pits", []):
		var pr: Rect2 = pit_v.rect
		_img_fill_rect(img, cx + pr.position.x * scale_m, cy + pr.position.y * scale_m, pr.size.x * scale_m, pr.size.y * scale_m, pit_c)

	# Pass 1: Elevated walkable platforms & bridges (height <= 3.1m & large area)
	var colliders: Array = map_data.get("colliders", [])
	for ab_v in colliders:
		var ab: AABB = ab_v
		if ab.size.x > 80.0 or ab.size.z > 80.0: continue
		if ab.position.y <= 0.1 and ab.size.y >= 1.1 and ab.size.y <= 3.05 and ab.size.x * ab.size.z >= 26.0:
			var rx := cx + ab.position.x * scale_m
			var rz := cy + ab.position.z * scale_m
			var rw := ab.size.x * scale_m
			var rh := ab.size.z * scale_m
			_img_fill_rect(img, rx, rz, rw, rh, high_c)
			_img_stroke_rect(img, rx, rz, rw, rh, Color(0.36, 0.49, 0.60, 1.0))

	# Pass 1b: Ramps & stairs rendered with crisp parallel elevation tread lines
	for rm_v in map_data.get("ramps", []):
		var rm: Dictionary = rm_v
		var rx := cx + float(rm.min_x) * scale_m
		var rz := cy + float(rm.min_z) * scale_m
		var rw := (float(rm.max_x) - float(rm.min_x)) * scale_m
		var rh := (float(rm.max_z) - float(rm.min_z)) * scale_m
		_img_fill_rect(img, rx, rz, rw, rh, Color(0.20, 0.30, 0.38, 1.0))
		var axis := String(rm.get("axis", "z"))
		if axis == "x":
			var steps := maxi(2, int(rw / 3.0))
			for si in steps:
				var lx := int(roundf(rx + float(si) * (rw / float(steps))))
				for py in range(maxi(0, int(rz)), mini(res, int(rz + rh))):
					if lx >= 0 and lx < res: img.set_pixel(lx, py, Color(0.36, 0.50, 0.62, 1.0))
		else:
			var steps := maxi(2, int(rh / 3.0))
			for si in steps:
				var ly := int(roundf(rz + float(si) * (rh / float(steps))))
				for px in range(maxi(0, int(rx)), mini(res, int(rx + rw))):
					if ly >= 0 and ly < res: img.set_pixel(px, ly, Color(0.36, 0.50, 0.62, 1.0))

	# Pass 2: Tactical cover props (crates, carts, barrels: compact footprint, height 0.7..2.9m)
	for ab_v in colliders:
		var ab: AABB = ab_v
		if ab.size.x > 80.0 or ab.size.z > 80.0 or ab.size.y < 0.75: continue
		if ab.size.y <= 3.1 and ab.size.x * ab.size.z < 26.0:
			var rx := cx + ab.position.x * scale_m
			var rz := cy + ab.position.z * scale_m
			var rw := maxf(2.0, ab.size.x * scale_m)
			var rh := maxf(2.0, ab.size.z * scale_m)
			_img_fill_rect(img, rx, rz, rw, rh, cover_fill)
			_img_stroke_rect(img, rx, rz, rw, rh, cover_edge)

	# Pass 3: Architectural solid walls & buildings (height > 3.1m) with crisp blueprint borders!
	for ab_v in colliders:
		var ab: AABB = ab_v
		if ab.size.x > 80.0 or ab.size.z > 80.0: continue
		if ab.size.y > 3.1:
			var rx := cx + ab.position.x * scale_m
			var rz := cy + ab.position.z * scale_m
			var rw := maxf(2.0, ab.size.x * scale_m)
			var rh := maxf(2.0, ab.size.z * scale_m)
			_img_fill_rect(img, rx, rz, rw, rh, wall_fill)
			_img_stroke_rect(img, rx, rz, rw, rh, wall_edge)

	# Pass 4: Diagonal-hatched Bombsite A (crimson) & Bombsite B (amber) plant zones!
	var s_rad := float(map_data.get("site_radius", 7.0)) * scale_m * 0.95
	for pair in [[Vector2(map_data.get("site_a", CSMapBuilder.SITE_A)), CRIMSON], [Vector2(map_data.get("site_b", CSMapBuilder.SITE_B)), T_AMBER]]:
		var sc: Vector2 = pair[0]
		var col: Color = pair[1]
		var x0 := int(roundf(cx + sc.x * scale_m - s_rad))
		var y0 := int(roundf(cy + sc.y * scale_m - s_rad))
		var x1 := int(roundf(cx + sc.x * scale_m + s_rad))
		var y1 := int(roundf(cy + sc.y * scale_m + s_rad))
		for py in range(maxi(0, y0), mini(res, y1)):
			for px in range(maxi(0, x0), mini(res, x1)):
				var base := img.get_pixel(px, py)
				var hatch := ((px + py) % 5 == 0)
				img.set_pixel(px, py, base.lerp(col, 0.42 if hatch else 0.18))
		_img_stroke_rect(img, float(x0), float(y0), float(x1 - x0), float(y1 - y0), Color(col, 0.85))

	# Outer arena perimeter crisp border
	_img_stroke_rect(img, cx - 46.0 * scale_m, cy - 44.0 * scale_m, 92.0 * scale_m, 88.0 * scale_m, wall_edge)
	return ImageTexture.create_from_image(img)


static func _img_fill_rect(img: Image, x0: float, y0: float, w: float, h: float, col: Color) -> void:
	var res_x := img.get_width()
	var res_y := img.get_height()
	var ix0 := clampi(int(floorf(x0)), 0, res_x)
	var iy0 := clampi(int(floorf(y0)), 0, res_y)
	var ix1 := clampi(int(ceilf(x0 + w)), 0, res_x)
	var iy1 := clampi(int(ceilf(y0 + h)), 0, res_y)
	for py in range(iy0, iy1):
		for px in range(ix0, ix1):
			img.set_pixel(px, py, col)


static func _img_stroke_rect(img: Image, x0: float, y0: float, w: float, h: float, col: Color) -> void:
	var res_x := img.get_width()
	var res_y := img.get_height()
	var ix0 := clampi(int(floorf(x0)), 0, res_x - 1)
	var iy0 := clampi(int(floorf(y0)), 0, res_y - 1)
	var ix1 := clampi(int(ceilf(x0 + w)) - 1, 0, res_x - 1)
	var iy1 := clampi(int(ceilf(y0 + h)) - 1, 0, res_y - 1)
	for px in range(ix0, ix1 + 1):
		img.set_pixel(px, iy0, col)
		img.set_pixel(px, iy1, col)
	for py in range(iy0, iy1 + 1):
		img.set_pixel(ix0, py, col)
		img.set_pixel(ix1, py, col)


static func draw_map_thumb(hud: Control, map_id: String, rect: Rect2, accent: Color) -> void:
	## Stylized architectural biome preview thumbnail rendered inside each F6 Map Picker card!
	var r := rect
	match map_id:
		"de_dust2":
			# Sahara Desert Amber Sky + Sun + Sandstone Arch & Mesa Silhouette
			hud.draw_rect(r, Color("4b6b88"))
			hud.draw_rect(Rect2(r.position.x, r.position.y + r.size.y * 0.34, r.size.x, r.size.y * 0.32), Color("c49664"))
			hud.draw_circle(Vector2(r.position.x + r.size.x * 0.74, r.position.y + r.size.y * 0.28), r.size.y * 0.13, Color("ffe3a6"))
			_fill_poly(hud, r, [Vector2(0.0, 0.72), Vector2(0.24, 0.44), Vector2(0.46, 0.44), Vector2(0.56, 0.64), Vector2(1.0, 0.64), Vector2(1.0, 1.0), Vector2(0.0, 1.0)], Color("9c7850"))
			_fill_poly(hud, r, [Vector2(0.54, 0.34), Vector2(0.92, 0.34), Vector2(0.92, 0.88), Vector2(0.78, 0.88), Vector2(0.78, 0.56), Vector2(0.68, 0.56), Vector2(0.68, 0.88), Vector2(0.54, 0.88)], Color("d8be90"))
			hud.draw_rect(Rect2(r.position.x, r.position.y + r.size.y * 0.82, r.size.x, r.size.y * 0.18), Color("7a6042"))
		"de_mirage":
			# Moroccan High-Noon Sapphire Sky + Whitewashed Dome & Palace Terrace + Turquoise Awning
			hud.draw_rect(r, Color("2a5d98"))
			hud.draw_rect(Rect2(r.position.x, r.position.y + r.size.y * 0.42, r.size.x, r.size.y * 0.28), Color("6aa4d4"))
			hud.draw_circle(Vector2(r.position.x + r.size.x * 0.34, r.position.y + r.size.y * 0.44), r.size.y * 0.18, Color("ece2ce"))
			_fill_poly(hud, r, [Vector2(0.06, 0.44), Vector2(0.62, 0.44), Vector2(0.62, 0.88), Vector2(0.06, 0.88)], Color("e2d5be"))
			_fill_poly(hud, r, [Vector2(0.58, 0.30), Vector2(0.96, 0.30), Vector2(0.96, 0.88), Vector2(0.58, 0.88)], Color("c47a5e"))
			hud.draw_rect(Rect2(r.position.x + r.size.x * 0.14, r.position.y + r.size.y * 0.62, r.size.x * 0.38, r.size.y * 0.08), Color("18889c"))
			hud.draw_rect(Rect2(r.position.x, r.position.y + r.size.y * 0.82, r.size.x, r.size.y * 0.18), Color("b8a890"))
		"de_inferno":
			# Tuscan Golden-Hour Sunset + Terracotta Pitched Villas + Cypress & Cobblestone
			hud.draw_rect(r, Color("565a84"))
			hud.draw_rect(Rect2(r.position.x, r.position.y + r.size.y * 0.26, r.size.x, r.size.y * 0.36), Color("d98c5f"))
			hud.draw_circle(Vector2(r.position.x + r.size.x * 0.28, r.position.y + r.size.y * 0.32), r.size.y * 0.14, Color("ffd28c"))
			# Pitched Tuscan terracotta roofs + cream/sage villas + cypress silhouette
			_fill_poly(hud, r, [Vector2(0.04, 0.56), Vector2(0.28, 0.36), Vector2(0.52, 0.56)], Color("b83c24"))
			_fill_poly(hud, r, [Vector2(0.08, 0.56), Vector2(0.48, 0.56), Vector2(0.48, 0.86), Vector2(0.08, 0.86)], Color("dfccb0"))
			_fill_poly(hud, r, [Vector2(0.46, 0.48), Vector2(0.72, 0.28), Vector2(0.96, 0.48)], Color("9c321e"))
			_fill_poly(hud, r, [Vector2(0.50, 0.48), Vector2(0.92, 0.48), Vector2(0.92, 0.86), Vector2(0.50, 0.86)], Color("8ca284"))
			_fill_poly(hud, r, [Vector2(0.42, 0.86), Vector2(0.46, 0.42), Vector2(0.50, 0.86)], Color("264a28"))
			hud.draw_rect(Rect2(r.position.x, r.position.y + r.size.y * 0.82, r.size.x, r.size.y * 0.18), Color("4f5662"))
		_:
			# Mediterranean Coastal Skyport Fortress + Turquoise Sea + Watchtower
			hud.draw_rect(r, Color("2472a6"))
			hud.draw_rect(Rect2(r.position.x, r.position.y + r.size.y * 0.46, r.size.x, r.size.y * 0.24), Color("68c4df"))
			hud.draw_rect(Rect2(r.position.x, r.position.y + r.size.y * 0.68, r.size.x, r.size.y * 0.32), Color("147c96"))
			_fill_poly(hud, r, [Vector2(0.10, 0.30), Vector2(0.32, 0.30), Vector2(0.32, 0.82), Vector2(0.10, 0.82)], Color("e8d2a2"))
			_fill_poly(hud, r, [Vector2(0.28, 0.52), Vector2(0.88, 0.52), Vector2(0.88, 0.82), Vector2(0.28, 0.82)], Color("d6bc88"))
			_fill_poly(hud, r, [Vector2(0.08, 0.30), Vector2(0.21, 0.18), Vector2(0.34, 0.30)], Color("c4542e"))
	hud.draw_rect(r, Color(accent, 0.78), false, 1.3)
