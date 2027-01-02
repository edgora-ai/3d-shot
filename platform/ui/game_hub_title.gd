class_name PlatformGameHubTitle
extends RefCounted
## Layer 2 Platform 3-Flagship + Arena/Utility Card Launcher Hub Renderer & Hit-Test Geometry.
## Zero upward dependencies on games/* or root *.gd: receives HUD canvas + mode metadata.
## Guarantees zero pairwise overlap across 1280x720, 1440x810, 1600x720, and 1024x768.

const PlatIcons = preload("res://platform/input/mobile_touch_icons.gd")


static func _left_x(sz: Vector2) -> float:
	return clampf(sz.x * 0.042, 24.0, 68.0)


static func _left_w(sz: Vector2) -> float:
	return clampf(sz.x * 0.275, 344.0, 396.0)


static func _right_w(sz: Vector2) -> float:
	return clampf(sz.x * 0.225, 286.0, 326.0)


static func _right_x(sz: Vector2) -> float:
	return sz.x - _right_w(sz) - clampf(sz.x * 0.028, 22.0, 42.0)


static func _s(sz: Vector2) -> float:
	return clampf(minf(sz.y / 810.0, sz.x / 1440.0), 0.84, 1.12)


static func title_settings_rect(sz: Vector2) -> Rect2:
	var s := _s(sz)
	var lx := _left_x(sz)
	return Rect2(lx, sz.y - roundf(58.0 * s), roundf(178.0 * s), roundf(42.0 * s))


static func start_rect(sz: Vector2) -> Rect2:
	var s := _s(sz)
	var lx := _left_x(sz) + 12.0
	var lw := _left_w(sz) - 24.0
	var card_y := roundf(sz.y * 0.345)
	return Rect2(lx, card_y + roundf(34.0 * s), lw, roundf(48.0 * s))


static func duo_rect(sz: Vector2) -> Rect2:
	var s := _s(sz)
	var lx := _left_x(sz) + 12.0
	var lw := _left_w(sz) - 24.0
	var card_y := roundf(sz.y * 0.505)
	return Rect2(lx, card_y + roundf(30.0 * s), lw, roundf(44.0 * s))


static func battle_rect(sz: Vector2, id: int) -> Rect2:
	var s := _s(sz)
	var lx := _left_x(sz) + 12.0
	var lw := _left_w(sz) - 24.0
	var base_y := duo_rect(sz).end.y + roundf(8.0 * s)
	var rh := roundf(40.0 * s)
	var gap := roundf(6.0 * s)
	return Rect2(lx, base_y + float(id) * (rh + gap), lw, rh)


static func bot_rect(sz: Vector2, index: int) -> Rect2:
	var s := _s(sz)
	var b2 := battle_rect(sz, 2)
	var gap := 8.0
	var bw := (b2.size.x - gap) * 0.5
	return Rect2(b2.position.x + float(index) * (bw + gap), b2.end.y + roundf(8.0 * s), bw, roundf(36.0 * s))


static func royale_rect(sz: Vector2) -> Rect2:
	var s := _s(sz)
	var rx := _right_x(sz) + 12.0
	var rw := _right_w(sz) - 24.0
	var top_y := roundf(22.0 * s)
	return Rect2(rx, top_y + roundf(28.0 * s), rw, roundf(48.0 * s))


static func map_selector_rect(sz: Vector2) -> Rect2:
	var s := _s(sz)
	var rr := royale_rect(sz)
	return Rect2(rr.position.x, rr.end.y + roundf(8.0 * s), rr.size.x, roundf(42.0 * s))


static func _cs_card_y(sz: Vector2) -> float:
	var s := _s(sz)
	return map_selector_rect(sz).end.y + roundf(42.0 * s)


static func cs_team_chip_rect(sz: Vector2) -> Rect2:
	var s := _s(sz)
	var rx := _right_x(sz) + 12.0
	var rw := _right_w(sz) - 24.0
	var gap := 5.0
	var cw := (rw - gap * 2.0) / 3.0
	return Rect2(rx, _cs_card_y(sz) + roundf(46.0 * s), cw, roundf(32.0 * s))


static func cs_diff_chip_rect(sz: Vector2) -> Rect2:
	var t := cs_team_chip_rect(sz)
	return Rect2(t.end.x + 5.0, t.position.y, t.size.x, t.size.y)


static func cs_fmt_chip_rect(sz: Vector2) -> Rect2:
	var d := cs_diff_chip_rect(sz)
	return Rect2(d.end.x + 5.0, d.position.y, d.size.x, d.size.y)


static func cs_map_chip_rect(sz: Vector2, index: int) -> Rect2:
	var s := _s(sz)
	var rx := _right_x(sz) + 12.0
	var rw := _right_w(sz) - 24.0
	var gap := 5.0
	var cw := (rw - gap * 3.0) / 4.0
	var y := cs_team_chip_rect(sz).end.y + roundf(5.0 * s)
	return Rect2(rx + float(index) * (cw + gap), y, cw, roundf(32.0 * s))


static func cs_rect(sz: Vector2) -> Rect2:
	var s := _s(sz)
	var rx := _right_x(sz) + 12.0
	var rw := _right_w(sz) - 24.0
	var y := cs_map_chip_rect(sz, 0).end.y + roundf(8.0 * s)
	return Rect2(rx, y, rw, roundf(50.0 * s))


static func online_rect(sz: Vector2) -> Rect2:
	var s := _s(sz)
	var rx := _right_x(sz) + 12.0
	var rw := _right_w(sz) - 24.0
	var y := cs_rect(sz).end.y + roundf(26.0 * s)
	return Rect2(rx, y, rw, roundf(42.0 * s))


static func studio_rect(sz: Vector2) -> Rect2:
	var s := _s(sz)
	var o := online_rect(sz)
	return Rect2(o.position.x, o.end.y + roundf(7.0 * s), o.size.x, roundf(42.0 * s))


static func runner_rect(sz: Vector2) -> Rect2:
	var s := _s(sz)
	var st := studio_rect(sz)
	return Rect2(st.position.x, st.end.y + roundf(7.0 * s), st.size.x, roundf(42.0 * s))


static func draw_title(h: CanvasItem, cs_meta: Dictionary) -> void:
	var g: Node = h.game
	var sz: Vector2 = h.size
	var s := _s(sz)
	var mp: Vector2 = h.get_local_mouse_position()
	var mob: bool = g.is_mobile_ui()
	var pulse := 0.72 + 0.28 * sin(float(h.animation) * 3.0)

	h.draw_texture_rect(h.veil, Rect2(Vector2.ZERO, sz), false)
	# Soft editorial edge scrims (keep hero & bay center bright and unobstructed)
	var lw_scrim := sz.x * 0.42
	h.draw_polygon(
		PackedVector2Array([Vector2.ZERO, Vector2(lw_scrim, 0.0), Vector2(lw_scrim, sz.y), Vector2(0.0, sz.y)]),
		PackedColorArray([Color(0.02, 0.07, 0.12, 0.56), Color(0.02, 0.07, 0.12, 0.0), Color(0.02, 0.07, 0.12, 0.0), Color(0.02, 0.07, 0.12, 0.56)])
	)
	var rw_scrim := sz.x * 0.36
	h.draw_polygon(
		PackedVector2Array([Vector2(sz.x - rw_scrim, 0.0), Vector2(sz.x, 0.0), Vector2(sz.x, sz.y), Vector2(sz.x - rw_scrim, sz.y)]),
		PackedColorArray([Color(0.02, 0.06, 0.11, 0.0), Color(0.02, 0.06, 0.11, 0.54), Color(0.02, 0.06, 0.11, 0.54), Color(0.02, 0.06, 0.11, 0.0)])
	)

	var lx := _left_x(sz)
	var lw := _left_w(sz)
	var rx := _right_x(sz)
	var rw := _right_w(sz)

	# ── Brand Header + Unified Career Telemetry Ribbon ──────────────────────
	var hy := roundf(sz.y * 0.085)
	h.draw_arc(Vector2(lx + 12.0, hy), 9.5, 0.0, TAU, 24, Color(h.MINT, 0.85), 1.4, true)
	h.diamond(Vector2(lx + 12.0, hy), 3.4, h.MINT)
	h.text("SKYWAKE HUB  ·  " + String(h.Island.MAP_TAGS[g.world.map_id]), Vector2(lx + 30.0, hy + 5.0), roundi(12.0 * s), Color(h.MINT, 0.92), 0, h.letters, 1)
	h.text("风屿行者", Vector2(lx - 2.0, hy + roundf(74.0 * s)), roundi(68.0 * s), h.MILK, 0, h.serif, 2)
	h.text("S  K  Y  W  A  K  E    ·    FLAGSHIP TRI-MODE EDITION", Vector2(lx + 4.0, hy + roundf(102.0 * s)), roundi(13.0 * s), h.MINT, 0, h.letters, 1)
	h.stroke(Vector2(lx, hy + roundf(116.0 * s)), Vector2(lx + lw, hy + roundf(116.0 * s)), Color(h.GOLD, 0.45), 1.2)

	if g.progress:
		var stat_rc := Rect2(lx, hy + roundf(124.0 * s), lw, roundf(30.0 * s))
		h.draw_rect(stat_rc, Color("061420cc"))
		h.draw_rect(stat_rc, Color(h.GOLD, 0.34), false, 1.0)
		var career_txt := "风币 %d · 吃鸡 %d胜 · CS %d胜/%d杀 · 风塔 %d/6" % [
			int(g.progress.credits), int(g.progress.br_wins), int(g.progress.cs_wins), int(g.progress.cs_kills), g.progress.lit.size()
		]
		h.text(career_txt, Vector2(stat_rc.position.x + 10.0, stat_rc.get_center().y + 4.5), roundi(11.5 * s), h.GOLD, 0, h.ui, 0)

	# ── FLAGSHIP PILLAR 01: Open World Exploration (Left Upper) ──────────────
	var sr := start_rect(sz)
	var ow_card := Rect2(lx, sr.position.y - roundf(34.0 * s), lw, sr.size.y + roundf(62.0 * s))
	var map_tint: Color = h.MINT if g.world.map_id == 0 else (Color("ffb05c") if g.world.map_id == 1 else Color("8ce4ff"))
	h.chamfer_panel(ow_card, Color("071826e6"), Color(map_tint, 0.72), map_tint, false, 9.0)
	h.draw_rect(Rect2(ow_card.position.x + 2.0, ow_card.position.y + 1.0, ow_card.size.x - 4.0, roundf(26.0 * s)), Color(map_tint, 0.12))
	PlatIcons.draw_mode_emblem(h, "open_world", Vector2(ow_card.position.x + 22.0, ow_card.position.y + roundf(15.0 * s)), 8.5 * s, map_tint)
	h.text("旗舰 01  ·  风屿开放世界", Vector2(ow_card.position.x + 36.0, ow_card.position.y + roundf(20.0 * s)), roundi(12.0 * s), map_tint, 0, h.ui, 0)
	h.text("67 km² · " + String(h.Island.MAP_SHORT[g.world.map_id]), Vector2(ow_card.end.x - 14.0, ow_card.position.y + roundf(20.0 * s)), roundi(11.0 * s), Color(h.GOLD, 0.92), 2, h.ui, 0)

	var hov_start := sr.has_point(mp)
	h.draw_rect(sr, Color("10465cf6") if hov_start else Color("0a3142ec"))
	h.draw_rect(Rect2(sr.position, Vector2(4.5, sr.size.y)), h.GOLD if hov_start else h.MINT)
	h.draw_rect(sr, Color(h.GOLD if hov_start else h.MINT, 0.94), false, 1.6)
	h.diamond(Vector2(sr.position.x + 20.0, sr.get_center().y), 5.6, Color(h.MINT, pulse))
	h.text("继续旅途" if g.progress.lit.size() > 0 else "自由探索", Vector2(sr.position.x + 40.0, sr.get_center().y + 7.5), roundi(21.0 * s), h.WHITE, 0, h.serif, 1)
	h.text("点击启程 ›" if mob else "ENTER", Vector2(sr.end.x - 14.0, sr.get_center().y + 5.0), roundi(13.0 * s), Color(h.GOLD if hov_start else h.MINT, 0.98), 2, h.ui if mob else h.letters, 0)
	h.text("风塔 %d/6 · 风晶 %d/24 · 超跑/滑翔/神庙/6种机甲" % [g.progress.lit.size(), g.progress.shards.size()], Vector2(ow_card.position.x + 14.0, ow_card.end.y - roundf(9.0 * s)), roundi(10.8 * s), Color(h.MILK, 0.80), 0, h.ui, 0)

	# ── EXTRA MODES DOCK: Arena & Co-op (Left Lower — visually subordinate) ──
	var dr := duo_rect(sz)
	var b_opt := bot_rect(sz, 0)
	var ar_card := Rect2(lx, dr.position.y - roundf(30.0 * s), lw, b_opt.end.y - dr.position.y + roundf(42.0 * s))
	h.chamfer_panel(ar_card, Color("05101ac4"), Color(h.MILK, 0.24), Color(h.GOLD, 0.65), false, 7.0)
	PlatIcons.draw_mode_emblem(h, "arena_coop", Vector2(ar_card.position.x + 20.0, ar_card.position.y + roundf(14.5 * s)), 7.2 * s, Color(h.GOLD, 0.82))
	h.text("扩展玩法  ·  共鸣竞技与双人试炼", Vector2(ar_card.position.x + 34.0, ar_card.position.y + roundf(19.5 * s)), roundi(11.0 * s), Color(h.MILK, 0.78), 0, h.ui, 0)

	var hov_duo := dr.has_point(mp)
	h.glass_pill(dr, hov_duo, false, h.MINT if hov_duo else Color(h.MINT, 0.45))
	if not mob: h.text("O", Vector2(dr.position.x + 18.0, dr.get_center().y + 5.0), roundi(13.0 * s), h.MINT, 1, h.letters, 0)
	h.text("双人共鸣", Vector2(dr.position.x + (14.0 if mob else 36.0), dr.get_center().y + 6.0), roundi(16.5 * s), h.MILK, 0, h.ui, 0)
	h.text("AI 队友 / 局域网", Vector2(dr.end.x - 12.0, dr.get_center().y + 5.0), roundi(12.0 * s), Color(h.MILK, 0.74), 2, h.ui, 0)

	for i in h.Arena.KEYS.size():
		var br := battle_rect(sz, i)
		var hov_b := br.has_point(mp)
		h.glass_pill(br, hov_b, false, h.GOLD if hov_b else Color(h.MILK, 0.22))
		if not mob: h.text(OS.get_keycode_string(h.Arena.KEYS[i]), Vector2(br.position.x + 18.0, br.get_center().y + 5.0), roundi(12.5 * s), h.MINT if hov_b else h.GOLD, 1, h.letters, 0)
		h.text(String(h.Arena.NAMES[i]), Vector2(br.position.x + (14.0 if mob else 36.0), br.get_center().y + 5.5), roundi(15.5 * s), h.MILK, 0, h.ui, 0)
		h.text(["三波生存", g.arena.team_label(), "单人挑战"][i], Vector2(br.end.x - 12.0, br.get_center().y + 5.0), roundi(12.0 * s), Color(h.MILK, 0.72), 2, h.ui, 0)

	var bot_opts := [("" if mob else "F2 · ") + String(h.Arena.LEVELS[g.arena.difficulty]), ("" if mob else "F3 · ") + String(g.arena.team_label())]
	for idx in 2:
		var opt_r := bot_rect(sz, idx)
		var hov_o := opt_r.has_point(mp)
		h.glass_pill(opt_r, hov_o, false, h.GOLD if hov_o else Color(h.MILK, 0.20))
		h.text(bot_opts[idx] + " ›", opt_r.get_center() + Vector2(0.0, 5.0), roundi(13.0 * s), h.MINT if hov_o else Color(h.MILK, 0.85), 1, h.ui, 0)

	# ── FLAGSHIP PILLAR 02: Battle Royale + World Realm Switcher (Right Top) ─
	var rr := royale_rect(sz)
	var msr := map_selector_rect(sz)
	var br_card := Rect2(rx, rr.position.y - roundf(28.0 * s), rw, msr.end.y - rr.position.y + roundf(60.0 * s))
	h.chamfer_panel(br_card, Color("170e13e6"), Color("ff8c42", 0.72), Color("ff8c42"), true, 9.0)
	h.draw_rect(Rect2(br_card.position.x + 2.0, br_card.position.y + 1.0, br_card.size.x - 4.0, roundf(24.0 * s)), Color("ff8c42", 0.14))
	PlatIcons.draw_mode_emblem(h, "battle_royale", Vector2(br_card.position.x + 22.0, br_card.position.y + roundf(13.5 * s)), 8.0 * s, Color("ff9e58"))
	h.text("旗舰 02  ·  苍穹大逃杀", Vector2(br_card.position.x + 36.0, br_card.position.y + roundf(18.5 * s)), roundi(12.0 * s), Color("ff9e58"), 0, h.ui, 0)
	var br_hov := rr.has_point(mp)
	h.draw_rect(rr, Color("381d22f6") if br_hov else Color("241319ec"))
	h.draw_rect(Rect2(rr.end.x - 4.5, rr.position.y, 4.5, rr.size.y), Color("ff8c42"))
	h.draw_rect(rr, Color(h.GOLD if br_hov else Color("ff8c42"), 0.94), false, 1.5)
	h.diamond(Vector2(rr.position.x + 18.0, rr.get_center().y), 5.2, Color("ff9b48", pulse))
	if not mob: h.text("R", Vector2(rr.position.x + 34.0, rr.get_center().y + 5.0), roundi(13.0 * s), h.GOLD, 1, h.letters, 0)
	h.text("苍穹吃鸡 · 30人空降", Vector2(rr.position.x + (34.0 if mob else 48.0), rr.get_center().y + 6.5), roundi(17.5 * s), h.WHITE, 0, h.serif, 0)

	var ms_hov := msr.has_point(mp)
	h.draw_rect(msr, Color("102a3de8") if ms_hov else Color("071522d8"))
	h.draw_rect(Rect2(msr.end.x - 3.5, msr.position.y, 3.5, msr.size.y), map_tint)
	h.draw_rect(msr, Color(map_tint, 0.88 if ms_hov else 0.50), false, 1.1)
	if not mob: h.text("T", Vector2(msr.position.x + 18.0, msr.get_center().y + 5.0), roundi(13.0 * s), map_tint, 1, h.letters, 0)
	h.text("地图 · " + String(h.Island.MAP_SHORT[g.world.map_id]), Vector2(msr.position.x + (14.0 if mob else 36.0), msr.get_center().y + 5.5), roundi(15.5 * s), h.WHITE, 0, h.serif, 0)
	h.text("切换 ›", Vector2(msr.end.x - 12.0, msr.get_center().y + 5.0), roundi(12.5 * s), Color(h.MILK, 0.82), 2, h.ui, 0)
	var realm_sub: String = ["太平洋晴空群岛 · 30人跳伞缩圈", "炽阳红岩大漠 · 沙暴空降决战", "极光冰原峡湾 · 雪域战术求生"][clampi(int(g.world.map_id), 0, 2)]
	h.text(realm_sub, Vector2(br_card.position.x + 14.0, br_card.end.y - roundf(9.0 * s)), roundi(11.0 * s), Color(h.MILK, 0.78), 0, h.ui, 0)

	# ── FLAGSHIP PILLAR 03: CS 5v5 Tactical Defusal (Right Middle) ──────────
	var cs_top := _cs_card_y(sz)
	var csr := cs_rect(sz)
	var cs_card := Rect2(rx, cs_top, rw, csr.end.y - cs_top + roundf(12.0 * s))
	h.chamfer_panel(cs_card, Color("071724ec"), Color(h.MINT, 0.74), h.GOLD, true, 9.0)
	h.draw_rect(Rect2(cs_card.position.x + 2.0, cs_top + 1.0, cs_card.size.x - 4.0, roundf(23.0 * s)), Color(h.MINT, 0.12))
	PlatIcons.draw_mode_emblem(h, "cs_defusal", Vector2(cs_card.position.x + 22.0, cs_top + roundf(13.5 * s)), 8.0 * s, h.MINT)
	h.text("旗舰 03  ·  CS 5v5 战术爆破", Vector2(cs_card.position.x + 36.0, cs_top + roundf(18.5 * s)), roundi(12.0 * s), h.MINT, 0, h.ui, 0)

	var rk_name := String(cs_meta.get("rank_name", "白银新星"))
	var rk_col: Color = cs_meta.get("rank_col", h.GOLD)
	var rk_elo := int(cs_meta.get("elo", 1000))
	var rk_wins := int(cs_meta.get("wins", 0))
	var rk_bar := Rect2(rx + 12.0, cs_top + roundf(25.0 * s), rw - 24.0, roundf(20.0 * s))
	h.draw_rect(rk_bar, Color("081b2bd8"))
	h.draw_rect(rk_bar, Color(rk_col, 0.48), false, 1.0)
	h.text("段位 · %s (ELO %d · %d胜)" % [rk_name, rk_elo, rk_wins], rk_bar.get_center() + Vector2(0.0, 4.0), roundi(10.5 * s), rk_col, 1, h.ui, 0)

	var cs_is_ct := bool(cs_meta.get("is_ct", true))
	var ct_chip := cs_team_chip_rect(sz)
	var ct_hov := ct_chip.has_point(mp)
	var ct_col := Color("4ec8ff") if cs_is_ct else Color("ff9c48")
	h.draw_rect(ct_chip, Color(ct_col, 0.30 if ct_hov else 0.16))
	h.draw_rect(ct_chip, h.GOLD if ct_hov else ct_col, false, 1.2)
	h.text("阵营:%s" % ("CT" if cs_is_ct else "T"), ct_chip.get_center() + Vector2(0.0, 4.0), roundi(11.0 * s), ct_col, 1, h.ui, 0)

	var dc_r := cs_diff_chip_rect(sz)
	var dc_hov := dc_r.has_point(mp)
	h.draw_rect(dc_r, Color("14364ce8") if dc_hov else Color("0a2232dd"))
	h.draw_rect(dc_r, h.GOLD if dc_hov else Color(h.MINT, 0.55), false, 1.1)
	h.text("AI:" + String(cs_meta.get("diff_label", "标准")), dc_r.get_center() + Vector2(0.0, 4.0), roundi(11.0 * s), h.MINT, 1, h.ui, 0)

	var fc_r := cs_fmt_chip_rect(sz)
	var fc_hov := fc_r.has_point(mp)
	h.draw_rect(fc_r, Color("14364ce8") if fc_hov else Color("0a2232dd"))
	h.draw_rect(fc_r, h.GOLD if fc_hov else Color(h.GOLD, 0.55), false, 1.1)
	h.text(String(cs_meta.get("fmt_label", "MR6")), fc_r.get_center() + Vector2(0.0, 4.0), roundi(11.0 * s), h.GOLD, 1, h.ui, 0)

	var cs_maps: Array = cs_meta.get("maps", [])
	var sel_map_id := String(cs_meta.get("selected_map_id", "de_dust2"))
	for ci_m in cs_maps.size():
		var m_c: Dictionary = cs_maps[ci_m]
		var cr_m := cs_map_chip_rect(sz, ci_m)
		var is_c := String(m_c.id) == sel_map_id
		var hov_c := cr_m.has_point(mp)
		var acc_c: Color = m_c.accent
		h.draw_rect(cr_m, Color(acc_c, 0.32) if is_c else (Color("10283ae6") if hov_c else Color("061420cc")))
		h.draw_rect(cr_m, h.GOLD if hov_c else (acc_c if is_c else Color(h.MILK, 0.24)), false, 1.4 if is_c else 1.0)
		h.text(String(m_c.short), cr_m.get_center() + Vector2(0.0, 4.0), roundi(11.0 * s), h.GOLD if is_c else h.MILK, 1, h.letters, 0)

	var cs_map_cn := String(cs_meta.get("selected_map_cn", "炙热沙城 II"))
	h.option(csr, ("" if mob else "V  ") + "5v5 CS · %s [%s]" % [cs_map_cn, "CT" if cs_is_ct else "T"], true)

	# ── Platform Utility Dock (Right Lower: Co-op Lobby / Studio / Runner) ──
	var or_r := online_rect(sz)
	var run_r := runner_rect(sz)
	var dock := Rect2(rx, or_r.position.y - roundf(10.0 * s), rw, run_r.end.y - or_r.position.y + roundf(20.0 * s))
	h.draw_rect(dock, Color("061320c6"))
	h.draw_rect(dock, Color(h.MILK, 0.18), false, 1.0)
	h.option(or_r, ("" if mob else "I   ") + "多人组队 · 2–4 人", true)
	h.option(studio_rect(sz), ("" if mob else "Y   ") + "行者工坊 · 试装")
	var hov_run := run_r.has_point(mp)
	var r_tint: Color = h.MINT if int(g.hero.runner) == 0 else Color("ffbe5c")
	h.draw_rect(run_r, Color("102a3de6") if hov_run else Color("071522d8"))
	h.draw_rect(Rect2(run_r.end.x - 3.5, run_r.position.y, 3.5, run_r.size.y), r_tint)
	h.draw_rect(run_r, Color(r_tint, 0.92 if hov_run else 0.55), false, 1.1)
	if not mob: h.text("P", Vector2(run_r.position.x + 18.0, run_r.get_center().y + 5.0), roundi(13.0 * s), r_tint, 1, h.letters, 0)
	h.text(String(h.Avatar.RUNNERS[g.hero.runner]), Vector2(run_r.position.x + (14.0 if mob else 38.0), run_r.get_center().y + 6.0), roundi(16.5 * s), h.WHITE, 0, h.serif, 0)
	h.text("切换 ›", Vector2(run_r.end.x - 12.0, run_r.get_center().y + 5.0), roundi(12.5 * s), Color(h.MILK, 0.80), 2, h.ui, 0)

	# ── Mobile Direct Title Settings Button + Desktop Footer ────────────────
	if mob:
		var tsr := title_settings_rect(sz)
		var ts_hov := tsr.has_point(mp)
		h.draw_rect(tsr, Color("13384cf0") if ts_hov else Color("071a2ae2"))
		h.draw_rect(tsr, Color(h.GOLD, 0.88 if ts_hov else 0.65), false, 1.3)
		h.text("触控 · 帧率 · 键位设置", tsr.get_center() + Vector2(0.0, 5.0), roundi(12.5 * s), h.GOLD, 1, h.ui, 0)
	else:
		var footer := "K 镜头：" + ("减弱" if g.reduced_motion else "标准") + "  ·  N " + ("静音" if g.sound.muted else "声音开") + "  ·  L " + ("流畅" if g.performance_mode else "清晰") + "  ·  F11 全屏"
		var fw: float = h.ui.get_string_size(footer, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		var fbox := Rect2(lx, sz.y - 42.0, fw + 28.0, 26.0)
		h.draw_rect(fbox, Color("06131fb0"))
		h.draw_rect(fbox, Color(h.MILK, 0.14), false, 1.0)
		h.text(footer, Vector2(fbox.position.x + 14.0, fbox.position.y + 18.0), 13, Color(h.MILK, 0.82), 0, h.ui, 0)
