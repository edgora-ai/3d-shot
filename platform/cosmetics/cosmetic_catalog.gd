class_name SkywakeCosmetics
extends RefCounted
## Layer 3 Unified Character Skin (10 Styles) & Weapon Paint Finish (12 Finishes) Catalog.
## Index 0 for both Character Skin and Weapon Finish is strict NO-OP (0.000% impact on Golden Baselines #01-#21!).

const CHARACTER_SKINS: Array[Dictionary] = [
	{
		"name": "海岸原色", "tag": "经典默认",
		"recolor": false,
		"primary": "182230", "accent": "5ef6ff", "hair": "ffffff", "legs": "1840a8",
		"scarf_a": "189896", "scarf_b": "4aece4", "scarf_t": "ffdf86",
		"swatch": ["10968e", "ffbd56", "5ef6ff"],
	},
	{
		"name": "极光白雪", "tag": "极地高定",
		"recolor": true,
		"primary": "e6eff8", "accent": "4ee8ff", "hair": "cce8ff", "legs": "c8dcef",
		"scarf_a": "8ad8f8", "scarf_b": "eef8ff", "scarf_t": "58e4ff",
		"swatch": ["e6eff8", "4ee8ff", "cce8ff"],
	},
	{
		"name": "绯红女武神", "tag": "皇室红金",
		"recolor": true,
		"primary": "781828", "accent": "ffd262", "hair": "ff9eb4", "legs": "38121c",
		"scarf_a": "a81c30", "scarf_b": "ff5e62", "scarf_t": "ffd262",
		"swatch": ["8c1c2e", "ffd262", "ff9eb4"],
	},
	{
		"name": "黑金暗影", "tag": "曜石限定",
		"recolor": true,
		"primary": "15161b", "accent": "f6c452", "hair": "f4dfb2", "legs": "16161a",
		"scarf_a": "1e2028", "scarf_b": "423a2c", "scarf_t": "ffd05c",
		"swatch": ["181920", "f6c452", "f4dfb2"],
	},
	{
		"name": "霓虹赛博", "tag": "都市幻紫",
		"recolor": true,
		"primary": "26164a", "accent": "ff42cc", "hair": "c48aff", "legs": "20123d",
		"scarf_a": "5a20a8", "scarf_b": "ff42cc", "scarf_t": "4cf8ff",
		"swatch": ["361c6a", "ff42cc", "4cf8ff"],
	},
	{
		"name": "翡翠幽林", "tag": "特战吉利",
		"recolor": true,
		"primary": "1d4634", "accent": "64ffb4", "hair": "b8f8dc", "legs": "1a362a",
		"scarf_a": "1a5c40", "scarf_b": "5ef2a8", "scarf_t": "d8ffe8",
		"swatch": ["1d4634", "64ffb4", "b8f8dc"],
	},
	{
		"name": "樱落花嫁", "tag": "粉白高定",
		"recolor": true,
		"primary": "f4dce6", "accent": "ff78a8", "hair": "ffc2d8", "legs": "f2dae4",
		"scarf_a": "f07ca8", "scarf_b": "ffe6f0", "scarf_t": "ffda88",
		"swatch": ["f4dce6", "ff78a8", "ffc2d8"],
	},
	{
		"name": "沙漠幽灵", "tag": "战术沙狼",
		"recolor": true,
		"primary": "786448", "accent": "f0be62", "hair": "ebd8b0", "legs": "4a3e2e",
		"scarf_a": "886e48", "scarf_b": "d8ba82", "scarf_t": "ffd272",
		"swatch": ["786448", "f0be62", "ebd8b0"],
	},
	{
		"name": "深渊紫晶", "tag": "星穹暗紫",
		"recolor": true,
		"primary": "321e54", "accent": "b872ff", "hair": "d4b8ff", "legs": "24163e",
		"scarf_a": "46247a", "scarf_b": "a868ff", "scarf_t": "e8d4ff",
		"swatch": ["321e54", "b872ff", "d4b8ff"],
	},
	{
		"name": "烈焰机能", "tag": "潮牌橙黑",
		"recolor": true,
		"primary": "22252b", "accent": "ff6e24", "hair": "ffbe88", "legs": "1c1f24",
		"scarf_a": "b83c12", "scarf_b": "ff7e28", "scarf_t": "ffe078",
		"swatch": ["22252b", "ff6e24", "ffbe88"],
	},
]

const WEAPON_FINISHES: Array[Dictionary] = [
	{
		"name": "原铸经典", "inlay": "67fff1", "recolor": false,
		"primary": "2a3648", "secondary": "d8e2ec", "trim": "9aa8b8", "glow": "67fff1",
		"metal": 0.45, "rough": 0.36, "swatch": ["2e3c4e", "cfdbe6", "67fff1"],
	},
	{
		"name": "月白陶瓷", "inlay": "81caff", "recolor": true,
		"primary": "eef5fc", "secondary": "2c4870", "trim": "c4dcf8", "glow": "81caff",
		"metal": 0.28, "rough": 0.24, "swatch": ["eef5fc", "2c4870", "81caff"],
	},
	{
		"name": "龙纹流金", "inlay": "ffbd50", "recolor": true,
		"primary": "6a1c28", "secondary": "f6e2b8", "trim": "f4be44", "glow": "ffbd50",
		"metal": 0.72, "rough": 0.24, "swatch": ["6a1c28", "f4be44", "f6e2b8"],
	},
	{
		"name": "赛博霓虹", "inlay": "ff3ec8", "recolor": true,
		"primary": "221444", "secondary": "2ce6ff", "trim": "d458ff", "glow": "ff3ec8",
		"metal": 0.56, "rough": 0.26, "swatch": ["221444", "2ce6ff", "ff3ec8"],
	},
	{
		"name": "二西莫夫", "inlay": "ff6e1c", "recolor": true,
		"primary": "f2f4f7", "secondary": "ff6618", "trim": "1b1e24", "glow": "ff7828",
		"metal": 0.24, "rough": 0.30, "swatch": ["f2f4f7", "ff6618", "1b1e24"],
	},
	{
		"name": "翡翠渐变", "inlay": "3cff9e", "recolor": true,
		"primary": "0f4c36", "secondary": "24c882", "trim": "8effc8", "glow": "3cff9e",
		"metal": 0.78, "rough": 0.20, "swatch": ["0f4c36", "24c882", "3cff9e"],
	},
	{
		"name": "绯红之网", "inlay": "ff383c", "recolor": true,
		"primary": "8e121a", "secondary": "1a1c20", "trim": "d62830", "glow": "ff383c",
		"metal": 0.52, "rough": 0.30, "swatch": ["8e121a", "1a1c20", "ff383c"],
	},
	{
		"name": "曜石暗金", "inlay": "ffd468", "recolor": true,
		"primary": "16171c", "secondary": "2a2c34", "trim": "e8b848", "glow": "ffd468",
		"metal": 0.68, "rough": 0.28, "swatch": ["16171c", "e8b848", "ffd468"],
	},
	{
		"name": "冰川极光", "inlay": "5cf8ff", "recolor": true,
		"primary": "1c6896", "secondary": "d8f4ff", "trim": "74e8ff", "glow": "5cf8ff",
		"metal": 0.62, "rough": 0.22, "swatch": ["1c6896", "d8f4ff", "5cf8ff"],
	},
	{
		"name": "樱花浮世", "inlay": "ff8ec8", "recolor": true,
		"primary": "f4d6e4", "secondary": "e870a2", "trim": "f8d688", "glow": "ff8ec8",
		"metal": 0.30, "rough": 0.26, "swatch": ["f4d6e4", "e870a2", "f8d688"],
	},
	{
		"name": "荒漠迷彩", "inlay": "f0b84c", "recolor": true,
		"primary": "7a6242", "secondary": "4a5638", "trim": "c49a56", "glow": "f0b84c",
		"metal": 0.22, "rough": 0.62, "swatch": ["7a6242", "4a5638", "c49a56"],
	},
	{
		"name": "深渊紫焰", "inlay": "c45cff", "recolor": true,
		"primary": "1e1432", "secondary": "6c2cb8", "trim": "b46cff", "glow": "c45cff",
		"metal": 0.64, "rough": 0.26, "swatch": ["1e1432", "6c2cb8", "c45cff"],
	},
]

static var _wep_mat_cache := {}


static func clear_caches() -> void:
	_wep_mat_cache.clear()


static func skin_count() -> int:
	return CHARACTER_SKINS.size()


static func finish_count() -> int:
	return WEAPON_FINISHES.size()


static func skin_cfg(idx: int) -> Dictionary:
	return CHARACTER_SKINS[clampi(idx, 0, CHARACTER_SKINS.size() - 1)]


static func finish_cfg(idx: int) -> Dictionary:
	return WEAPON_FINISHES[clampi(idx, 0, WEAPON_FINISHES.size() - 1)]


static func finish_name(idx: int) -> String:
	return String(finish_cfg(idx).get("name", "原铸经典"))


static func skin_names() -> Array[String]:
	var out: Array[String] = []
	for s in CHARACTER_SKINS:
		out.append(String(s.name))
	return out


static func finish_names() -> Array[String]:
	var out: Array[String] = []
	for f in WEAPON_FINISHES:
		out.append(String(f.name))
	return out


static func finish_inlays() -> Array[String]:
	var out: Array[String] = []
	for f in WEAPON_FINISHES:
		out.append(String(f.inlay))
	return out


static func _get_wep_mat(finish_idx: int, role: String) -> StandardMaterial3D:
	var key := "%d_%s" % [finish_idx, role]
	if _wep_mat_cache.has(key):
		return _wep_mat_cache[key]
	var cfg := finish_cfg(finish_idx)
	var m := StandardMaterial3D.new()
	var base_metal := float(cfg.metal)
	var base_rough := float(cfg.rough)
	match role:
		"primary":
			m.albedo_color = Color(String(cfg.primary))
			m.metallic = base_metal
			m.roughness = base_rough
			if base_metal >= 0.55:
				m.clearcoat_enabled = true; m.clearcoat = 0.45
		"secondary":
			m.albedo_color = Color(String(cfg.secondary))
			m.metallic = clampf(base_metal * 0.65, 0.10, 0.72)
			m.roughness = clampf(base_rough + 0.08, 0.22, 0.68)
		"trim":
			m.albedo_color = Color(String(cfg.trim))
			m.metallic = clampf(base_metal + 0.25, 0.42, 0.92)
			m.roughness = clampf(base_rough - 0.06, 0.16, 0.42)
			m.clearcoat_enabled = true; m.clearcoat = 0.55
		"glow":
			var gc := Color(String(cfg.glow))
			m.albedo_color = gc
			m.metallic = 0.15; m.roughness = 0.18
			m.emission_enabled = true; m.emission = gc; m.emission_energy_multiplier = 2.6
		"grip":
			var gcol := Color(String(cfg.primary)).darkened(0.45)
			m.albedo_color = gcol.lerp(Color(0.11, 0.12, 0.14), 0.55)
			m.metallic = 0.08; m.roughness = 0.76
	_wep_mat_cache[key] = m
	return m


static func _classify_weapon_surface(sn: String) -> String:
	if "bore" in sn:
		return "" # Keep dark inner barrel bore untouched!
	if "glow" in sn or "plasma" in sn or "reticle" in sn or "tritium" in sn or "optic" in sn:
		return "glow"
	if "trim" in sn or "brass" in sn or "cam" in sn or "bolt" in sn or "guard" in sn or "chromebarrel" in sn or "suppressor" in sn:
		return "trim"
	if "ceramic" in sn or "walnut" in sn or "polymerframe" in sn or "satinedge" in sn or "smokemag" in sn or "gripaccent" in sn:
		return "secondary"
	if "grip" in sn or "rubber" in sn:
		return "grip"
	if "body" in sn or "receiver" in sn or "stampedsteel" in sn or "bluedmetal" in sn or "gunmetal" in sn or "chrome" in sn or "darksteel" in sn or "slide" in sn or "blade" in sn or "carbon" in sn or "polymer" in sn:
		return "primary"
	return ""


static func apply_weapon_finish(root_node: Node, finish_idx: int) -> void:
	## Applies selected weapon paint finish across ALL Open-World, BR V3 & CS 5v5 weapon GLBs!
	## Strict NO-OP when finish_idx <= 0 so all default Golden Baselines stay 0.000% untouched!
	if not is_instance_valid(root_node):
		return
	var clear_override := finish_idx <= 0
	for n in root_node.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if not mi or not mi.mesh:
			continue
		for s in mi.mesh.get_surface_count():
			if clear_override:
				mi.set_surface_override_material(s, null)
				continue
			var m := mi.mesh.surface_get_material(s)
			if not (m is StandardMaterial3D):
				continue
			var sn := m.resource_name.to_lower()
			var role := _classify_weapon_surface(sn)
			if not role.is_empty():
				mi.set_surface_override_material(s, _get_wep_mat(finish_idx, role))


static func apply_character_skin(hero: Node3D, outfit_idx: int) -> void:
	## Live-updates character skin shader uniforms (cloth, trim, hair dye, leg stockings, aero pack & scarf)
	## in <0.2ms without rebuilding the skeleton! Strict restore to exact base when outfit_idx <= 0.
	if not is_instance_valid(hero) or not is_instance_valid(hero.pro_root):
		return
	hero.outfit = clampi(outfit_idx, 0, CHARACTER_SKINS.size() - 1)
	var sk := skin_cfg(hero.outfit)
	var recolor := bool(sk.recolor)
	var p_col := Color(String(sk.primary))
	var a_col := Color(String(sk.accent))
	var h_col := Color(String(sk.hair))
	var l_col := Color(String(sk.legs))
	for mi_n in hero.pro_root.find_children("*", "MeshInstance3D", true, false):
		var mi := mi_n as MeshInstance3D
		if not mi or not mi.mesh:
			continue
		for s in mi.mesh.get_surface_count():
			var sm := mi.mesh.surface_get_material(s) as ShaderMaterial
			if sm == null:
				continue
			var mname := sm.resource_name.to_lower()
			var base_tint: Color = sm.get_meta("base_tint") if sm.has_meta("base_tint") else Color(sm.get_shader_parameter("albedo_tint"))
			if not sm.has_meta("base_tint"):
				sm.set_meta("base_tint", base_tint)
			var mtype: int = int(sm.get_shader_parameter("mat_type"))
			if mtype == 0:
				sm.set_shader_parameter("skin_recolor", 1.0 if recolor else 0.0)
				sm.set_shader_parameter("skin_primary", p_col)
				sm.set_shader_parameter("skin_accent", a_col)
				sm.set_shader_parameter("albedo_tint", base_tint)
			elif mtype == 1:
				var is_body_leg := "body" in mname and "face" not in mname
				sm.set_shader_parameter("skin_recolor", 1.0 if (recolor and is_body_leg) else 0.0)
				sm.set_shader_parameter("skin_legs", l_col)
				sm.set_shader_parameter("albedo_tint", base_tint)
			elif mtype == 2:
				sm.set_shader_parameter("albedo_tint", base_tint * h_col if recolor else base_tint)
			elif mtype == 4:
				if "glow" in mname:
					var base_e: Color = sm.get_meta("base_emit") if sm.has_meta("base_emit") else Color(sm.get_shader_parameter("emissive_col"))
					if not sm.has_meta("base_emit"):
						sm.set_meta("base_emit", base_e)
					sm.set_shader_parameter("emissive_col", a_col if recolor else base_e)
				elif "pearl" in mname:
					sm.set_shader_parameter("albedo_tint", p_col if recolor else base_tint)
				elif "trim" in mname:
					sm.set_shader_parameter("albedo_tint", a_col if recolor else base_tint)
	# Sync flowing twin coastal wind-scarf ribbons to skin palette
	var r_id: int = int(hero.runner)
	var base_hex := String(sk.scarf_a) if recolor else ("189896" if r_id == 0 else "b83a2c")
	var end_hex := String(sk.scarf_b) if recolor else ("4aece4" if r_id == 0 else "ff8c44")
	var trim_hex := String(sk.scarf_t) if recolor else ("ffdf86" if r_id == 0 else "80f8ee")
	for smat in hero.scarves:
		if smat is ShaderMaterial:
			(smat as ShaderMaterial).set_shader_parameter("silk_base", Color(base_hex))
			(smat as ShaderMaterial).set_shader_parameter("silk_end", Color(end_hex))
			(smat as ShaderMaterial).set_shader_parameter("embroidery", Color(trim_hex))


const STUDIO_BR_GUNS: Array[Dictionary] = [
	{"id": "ak47", "name": "AKM-47 突击步枪"},
	{"id": "m4a1", "name": "M416 战术步枪"},
	{"id": "mp9", "name": "MP9-X 冲锋枪"},
	{"id": "shotgun", "name": "S12K 霰弹枪"},
	{"id": "awp", "name": "AWM 狙击步枪"},
	{"id": "deagle", "name": "沙漠之鹰"},
]


static func studio_total_weapons(open_world_count: int) -> int:
	return open_world_count + STUDIO_BR_GUNS.size()


static func studio_weapon_label(slot: int, open_world_names: Array) -> String:
	if slot >= 0 and slot < open_world_names.size():
		return "%02d  /  %s" % [slot + 1, String(open_world_names[slot])]
	var bi := slot - open_world_names.size()
	if bi >= 0 and bi < STUDIO_BR_GUNS.size():
		return "%02d  /  %s (实弹)" % [slot + 1, String(STUDIO_BR_GUNS[bi].name)]
	return ""


static func studio_panel_scale(vp_size: Vector2) -> float:
	return clampf(minf((vp_size.x - 24.0) / 460.0, (vp_size.y - 24.0) / 624.0), 0.72, 1.0)


static func studio_panel_origin(vp_size: Vector2) -> Vector2:
	var sc := studio_panel_scale(vp_size)
	return Vector2(maxf(20.0, vp_size.x * 0.042), maxf(14.0, (vp_size.y - 624.0 * sc) * 0.5))


static func studio_button_rect(vp_size: Vector2, index: int) -> Rect2:
	var sc := studio_panel_scale(vp_size)
	var o := studio_panel_origin(vp_size)
	var base: Rect2
	match index:
		0: base = Rect2(18.0, 62.0, 404.0, 44.0)    # P Runner
		1: base = Rect2(18.0, 118.0, 404.0, 34.0)   # C Outfit header cycle
		2: base = Rect2(18.0, 294.0, 404.0, 34.0)   # R Finish header cycle
		3: base = Rect2(18.0, 488.0, 196.0, 42.0)   # <- Prev Weapon
		4: base = Rect2(226.0, 488.0, 196.0, 42.0)  # Next Weapon ->
		_: base = Rect2(18.0, 560.0, 404.0, 48.0)   # Enter Finish
	return Rect2(o + base.position * sc, base.size * sc)


static func studio_skin_rect(vp_size: Vector2, idx: int) -> Rect2:
	var sc := studio_panel_scale(vp_size)
	var o := studio_panel_origin(vp_size)
	var col := idx % 5
	var row := idx / 5
	return Rect2(o + Vector2(18.0 + float(col) * 82.0, 160.0 + float(row) * 60.0) * sc, Vector2(76.0, 52.0) * sc)


static func studio_finish_rect(vp_size: Vector2, idx: int) -> Rect2:
	var sc := studio_panel_scale(vp_size)
	var o := studio_panel_origin(vp_size)
	var col := idx % 6
	var row := idx / 6
	return Rect2(o + Vector2(18.0 + float(col) * 68.0, 336.0 + float(row) * 56.0) * sc, Vector2(62.0, 48.0) * sc)


static func finish_unlock_cost(idx: int) -> int:
	## First 4 finishes (0..3) are free; finishes 4..11 unlock via Wind Island Credits / CS rewards!
	if idx < 4:
		return 0
	return 160 + (idx - 4) * 90


static func is_finish_unlocked(progress: Variant, idx: int) -> bool:
	if idx < 4 or progress == null:
		return true
	var arr: Array = progress.unlocked_finishes
	return arr.has(idx)


static func next_unlocked_finish(progress: Variant, current: int, step := 1) -> int:
	var total := finish_count()
	var cur := clampi(current, 0, total - 1)
	var s := -1 if step < 0 else 1
	for off in range(1, total + 1):
		var cand := posmod(cur + off * s, total)
		if is_finish_unlocked(progress, cand):
			return cand
	return 0


static func _draw_swatch_card(h, r: Rect2, cols: Array, label: String, selected: bool, hovered: bool, lock_cost := 0) -> void:
	h.draw_rect(r, Color("0d2030ee") if selected else (Color("0a1a28dc") if hovered else Color("06131ed4")))
	# 3-stripe color swatch bar across upper half of tile
	var sw_h := 22.0
	var sw_w := (r.size.x - 10.0) / 3.0
	for ci in 3:
		var sr := Rect2(r.position.x + 5.0 + float(ci) * sw_w, r.position.y + 5.0, sw_w + (0.5 if ci < 2 else 0.0), sw_h)
		h.draw_rect(sr, Color(String(cols[ci])).darkened(0.45 if lock_cost > 0 else 0.0))
	h.draw_rect(Rect2(r.position.x + 5.0, r.position.y + 5.0, r.size.x - 10.0, sw_h), Color(1.0, 1.0, 1.0, 0.25), false, 1.0)
	if lock_cost > 0:
		h.text("%d币" % lock_cost, Vector2(r.get_center().x, r.position.y + 20.0), 10, h.GOLD, 1, h.letters, 1)
	var fs := 10 if label.length() >= 5 else 11
	h.text(label, Vector2(r.get_center().x, r.end.y - 8.0), fs, h.GOLD if selected else (Color(h.MILK, 0.65) if lock_cost > 0 else h.MILK), 1, h.ui, 0)
	h.draw_rect(r, h.GOLD if selected else (Color(h.MINT, 0.85) if hovered else Color(h.MILK, 0.22)), false, 2.0 if selected else 1.0)


static func draw_studio_ui(h) -> void:
	var game = h.game
	h.draw_texture_rect(h.veil, Rect2(Vector2.ZERO, h.size), false)
	var sc := studio_panel_scale(h.size)
	var o := studio_panel_origin(h.size)
	var panel := Rect2(o, Vector2(440.0, 624.0) * sc)
	h.chamfer_panel(panel, Color("05121ee8"), Color(h.MINT, 0.62), h.GOLD, false, 10.0)
	h.text("行 者 工 坊", o + Vector2(20.0, 38.0) * sc, roundi(30.0 * sc), h.WHITE, 0, h.serif, 1)
	h.text("10 款角色皮肤  ·  12 款武器涂装", o + Vector2(420.0, 35.0) * sc, roundi(12.0 * sc), h.MINT, 2, h.ui, 0)

	var r_id: int = int(game.hero.runner)
	var o_id: int = int(game.hero.outfit)
	var f_id: int = int(game.hero.finish)
	var sk := skin_cfg(o_id)
	var fn := finish_cfg(f_id)
	var mouse_p: Vector2 = h.get_local_mouse_position()
	var is_mob_st: bool = game.is_mobile_ui()

	# Button 0: Runner Switcher
	h.option(studio_button_rect(h.size, 0), ("" if is_mob_st else "P   ") + "行者   /   " + String(game.hero.RUNNERS[r_id]) + "   ›", false)

	# Section 1: 10 Character Skins (Header + 2x5 Visual Swatch Grid)
	var hdr1 := studio_button_rect(h.size, 1)
	h.draw_rect(hdr1, Color("091b2ac8"))
	h.draw_rect(hdr1, Color(h.MINT, 0.42), false, 1.0)
	h.text(("" if is_mob_st else "C  ") + "人物皮肤 (%d/10)  ·  %s" % [o_id + 1, String(sk.name)], hdr1.position + Vector2(12.0, 22.0) * sc, roundi(13.0 * sc), h.GOLD, 0, h.ui, 0)
	h.text(String(sk.tag), Vector2(hdr1.end.x - 12.0 * sc, hdr1.position.y + 22.0 * sc), roundi(12.0 * sc), h.MINT, 2, h.ui, 0)
	for si in CHARACTER_SKINS.size():
		var sr := studio_skin_rect(h.size, si)
		var scfg: Dictionary = CHARACTER_SKINS[si]
		_draw_swatch_card(h, sr, scfg.swatch, String(scfg.name), si == o_id, sr.has_point(mouse_p))

	# Section 2: 12 Weapon Finishes (Header + 2x6 Visual Swatch Grid)
	var hdr2 := studio_button_rect(h.size, 2)
	h.draw_rect(hdr2, Color("091b2ac8"))
	h.draw_rect(hdr2, Color(h.GOLD, 0.42), false, 1.0)
	h.text(("" if is_mob_st else "R  ") + "武器涂装 (%d/12)  ·  %s" % [f_id + 1, String(fn.name)], hdr2.position + Vector2(12.0, 22.0) * sc, roundi(13.0 * sc), h.GOLD, 0, h.ui, 0)
	var cred_s := "持有 %d 风币" % int(game.progress.credits) if game.progress else "全模式通用"
	h.text(cred_s, Vector2(hdr2.end.x - 12.0 * sc, hdr2.position.y + 22.0 * sc), roundi(12.0 * sc), Color(String(fn.inlay)), 2, h.ui, 0)
	for fi in WEAPON_FINISHES.size():
		var fr := studio_finish_rect(h.size, fi)
		var fc: Dictionary = WEAPON_FINISHES[fi]
		var lcost := 0 if is_finish_unlocked(game.progress, fi) else finish_unlock_cost(fi)
		_draw_swatch_card(h, fr, fc.swatch, String(fc.name).left(4), fi == f_id, fr.has_point(mouse_p), lcost)

	# Section 3: 14-Weapon Turntable Preview (8 Sci-Fi + 6 Real BR/CS Firearms!)
	var w_lbl := studio_weapon_label(int(game.preview_slot), game.hero.NAMES)
	h.text(w_lbl, o + Vector2(220.0, 474.0) * sc, roundi(19.0 * sc), h.GOLD, 1, h.serif, 1)
	h.option(studio_button_rect(h.size, 3), "<  上一件" if is_mob_st else "←  上一件", false)
	h.option(studio_button_rect(h.size, 4), "下一件  >" if is_mob_st else "下一件  →", false)
	var saving := "已自动保存" if game.settings_saved else "仅本次有效"
	var st_tip := ("拖动转身 · 点按钮切换 14 款武器 · " if is_mob_st else "拖动转身 · 滚轮切换 14 款武器 · ") + saving
	h.text(st_tip, o + Vector2(220.0, 548.0) * sc, roundi(12.0 * sc), Color(h.MILK, 0.85), 1, h.ui, 0)
	h.option(studio_button_rect(h.size, 5), "完成试装并返回" if is_mob_st else "Enter   完成试装并返回", true)


