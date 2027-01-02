class_name CSHudLayer
extends RefCounted
## Layer 3 Counter-Strike 5v5 Tactical HUD, True unproject_position Follow-Recoil Crosshair,
## Authentic LOS-Only Minimap Radar, Faction Buy Menu, Spectator Bar & Match-Over Progression.

const CT_BLUE := Color("4ec8ff")
const T_AMBER := Color("ff9c48")
const INK := Color("071522")
const MILK := Color("edf5ff")
const GOLD := Color("ffcf48")
const CRIMSON := Color("ff4842")
const MINT := Color("5ef6b8")

static var _buy_rects: Array[Dictionary] = []
static var _map_rects: Array[Dictionary] = []
static var _over_rects: Array[Dictionary] = []
static var _scope_cache_sz := Vector2.ZERO
static var _scope_polys: Array[PackedVector2Array] = []


static func clear_caches() -> void:
	_buy_rects.clear()
	_map_rects.clear()
	_over_rects.clear()
	_scope_cache_sz = Vector2.ZERO
	_scope_polys.clear()
	CSHudArt.clear_caches()


static func draw_cs_hud(hud: Control, cs: CSMatchState) -> void:
	var sz := hud.size
	var center := sz * 0.5
	var ui: Font = hud.ui
	var serif: Font = hud.serif
	var letters: Font = hud.letters
	var rules := cs.rules

	# 1. AWP Dual-Zoom Sniper Scope Reticle Overlay (with dynamic movement/settle reticle blur!)
	if cs.scoped_level > 0 and cs.player_alive and cs.active_weapon_id == "awp":
		_draw_sniper_scope(hud, cs, sz, center)

	# 1b. Inside-Smoke Full-Screen Volumetric Occlusion (ELIMINATES inside-smoke one-way wallhack!)
	if cs.player_alive and not cs.smoke_clouds.is_empty():
		var p_eye := cs._player_eye_world()
		var max_in_smoke := 0.0
		for sc in cs.smoke_clouds:
			if float(sc.get("life", 0.0)) <= 0.15:
				continue
			var s_ctr: Vector3 = Vector3(sc.pos) + Vector3.UP * 1.4
			var s_rad := float(sc.get("radius", 4.4))
			var s_bloom := clampf(float(sc.get("age", 1.0)) / 0.45, 0.0, 1.0)
			var s_fade := clampf(float(sc.get("life", 1.0)) / 1.2, 0.0, 1.0)
			var eff_r := s_rad * maxf(0.18, s_bloom * s_fade)
			var d_eye := p_eye.distance_to(s_ctr)
			if d_eye < eff_r:
				var dens := smoothstep(eff_r, eff_r * 0.56, d_eye) * 0.965
				max_in_smoke = maxf(max_in_smoke, dens)
		if max_in_smoke > 0.01:
			hud.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.68, 0.72, 0.75, max_in_smoke))

	# 2. 2-Stage Flashbang Whiteout Fade
	if cs.flash_blind > 0.01:
		var fb_a := 0.96 if cs.flash_blind >= 0.55 else pow(clampf(cs.flash_blind / 0.55, 0.0, 1.0), 1.55) * 0.96
		hud.draw_rect(Rect2(Vector2.ZERO, sz), Color(1.0, 0.99, 0.96, fb_a))

	# 2b. Damage Vignette & Directional Threat Arcs
	if cs.game and float(cs.game.red_edge) > 0.01:
		var re := clampf(float(cs.game.red_edge), 0.0, 1.0)
		if hud.get("vignette") != null:
			hud.draw_texture_rect(hud.vignette, Rect2(Vector2.ZERO, sz), false, Color(1.0, 0.24, 0.20, re * 0.68))
		else:
			hud.draw_rect(Rect2(Vector2.ZERO, Vector2(sz.x, 12.0)), Color(CRIMSON, re * 0.55))
			hud.draw_rect(Rect2(Vector2(0.0, sz.y - 12.0), Vector2(sz.x, 12.0)), Color(CRIMSON, re * 0.55))
	if cs.player_alive and not cs.damage_arcs.is_empty():
		var p_fwd := Vector2(-sin(cs.player_yaw), -cos(cs.player_yaw))
		var p_right := Vector2(cos(cs.player_yaw), -sin(cs.player_yaw))
		for da in cs.damage_arcs:
			var d_vec: Vector2 = Vector2(da.from_xz) - cs.player_local_xz
			if d_vec.length_squared() < 0.01: continue
			var dn := d_vec.normalized()
			var rel_ang := atan2(dn.dot(p_right), dn.dot(p_fwd)) - PI * 0.5
			var alpha := clampf(float(da.t) / 1.15, 0.0, 1.0)
			hud.draw_arc(center, 74.0, rel_ang - 0.24, rel_ang + 0.24, 14, Color(CRIMSON, alpha * 0.90), 5.0, true)

	# 3. Top-Center 5v5 Scoreboard
	_draw_top_scoreboard(hud, cs, center, ui, letters)

	# 4. Top-Left Authentic LOS-Only Tactical Radar
	_draw_tactical_radar(hud, cs, ui)

	# 5. Top-Right Kill Feed
	_draw_kill_feed(hud, cs, sz, ui)

	# 6. True Projected Follow-Recoil Crosshair + Hitmarker + Cleanly-Positioned Kill Emblem
	if cs.player_alive and cs.scoped_level <= 0 and not cs.buy_menu_open and not cs.map_picker_open and not cs.scoreboard_open and rules.phase != CoreDefusalRules.Phase.MATCH_OVER:
		_draw_dynamic_crosshair(hud, cs, center)
	if cs._kill_emblem_t > 0.01 and not cs.buy_menu_open and not cs.map_picker_open and not cs.scoreboard_open and rules.phase != CoreDefusalRules.Phase.MATCH_OVER:
		_draw_kill_emblem(hud, cs, sz, center, ui, letters)

	var mob_cs: bool = cs.game != null and cs.game.is_mobile_ui()
	# 7. Radial C4 Plant / Defuse Progress Ring or Contextual Objective Prompt (clears AWP scope mil-dots!)
	var prog_y_off := 152.0 if cs.scoped_level > 0 else 96.0
	if rules.plant_progress > 0.01:
		var rem_p := maxf(0.0, CoreDefusalRules.PLANT_DURATION - rules.plant_progress)
		_draw_progress_bar(hud, center + Vector2(0.0, prog_y_off), rules.plant_progress / CoreDefusalRules.PLANT_DURATION, "正在安放 C4 炸弹", rem_p, T_AMBER, ui, letters)
	elif rules.defuse_progress > 0.01:
		var rem_d := maxf(0.0, maxf(1.0, rules.defuse_needed) - rules.defuse_progress)
		_draw_progress_bar(hud, center + Vector2(0.0, prog_y_off), rules.defuse_progress / maxf(1.0, rules.defuse_needed), "正在拆除 C4 炸弹", rem_d, CT_BLUE, ui, letters)
	elif cs.player_alive and rules.is_live_combat() and rules.player_team == CoreDefusalRules.Team.T and cs.player_has_c4:
		var site := CSMapBuilder.site_at(cs.player_local_xz, cs.map_data, cs.player_y)
		if not site.is_empty():
			var pr_p := Rect2(center.x - 156.0, sz.y - 132.0, 312.0, 36.0)
			hud.draw_rect(pr_p, Color(INK, 0.92))
			hud.draw_rect(pr_p, Color(T_AMBER, 0.85), false, 1.4)
			if not mob_cs:
				CSHudArt.draw_keycap(hud, Vector2(pr_p.position.x + 14.0, pr_p.get_center().y), "E", GOLD, letters)
			hud.text(("按住「下包」在 %s 包点安放 C4" if mob_cs else "按住在 %s 包点安放 C4") % site, Vector2(center.x + (0.0 if mob_cs else 12.0), pr_p.position.y + 24.0), 15, GOLD, 1, ui, 0)
	elif cs.player_alive and rules.bomb_planted and rules.player_team == CoreDefusalRules.Team.CT:
		if cs._has_defuse_los():
			var pr := Rect2(center.x - 176.0, sz.y - 132.0, 352.0, 38.0)
			hud.draw_rect(pr, Color(INK, 0.92))
			hud.draw_rect(pr, Color(CT_BLUE, 0.85), false, 1.5)
			var t_sec := "5秒 · 拆弹器" if bool(cs.player_wallet.get("defuse_kit", false)) else "10秒"
			if not mob_cs:
				CSHudArt.draw_keycap(hud, Vector2(pr.position.x + 14.0, pr.get_center().y), "E", CT_BLUE, letters)
			hud.text(("按住「拆弹」拆除 C4 (%s)" if mob_cs else "按住拆除 C4 炸弹 (%s)") % t_sec, Vector2(center.x + (0.0 if mob_cs else 12.0), pr.position.y + 25.0), 15, CT_BLUE, 1, ui, 0)
	elif cs.player_alive and not cs.dropped_items.is_empty():
		var near_drop := CSDrops.nearest_pickup_for_player(cs)
		if not near_drop.is_empty():
			var did := String(near_drop.id)
			var dname := "C4 炸药包" if did == "c4" else String(cs.weapon_cfg(did).get("name", did))
			var verb := "拾取" if (did == "c4" or String(cs.player_wallet.get("primary" if int(near_drop.slot) == 1 else "secondary", "")).is_empty()) else "替换"
			var pr_d := Rect2(center.x - 160.0, sz.y - 132.0, 320.0, 36.0)
			hud.draw_rect(pr_d, Color(INK, 0.92))
			hud.draw_rect(pr_d, Color(GOLD, 0.82), false, 1.3)
			if not mob_cs:
				CSHudArt.draw_keycap(hud, Vector2(pr_d.position.x + 14.0, pr_d.get_center().y), "E", GOLD, letters)
			CSHudArt.draw_weapon_icon(hud, did, Rect2(pr_d.position.x + (18.0 if mob_cs else 46.0), pr_d.position.y + 6.0, 38.0, 24.0), GOLD)
			hud.text(("%s %s (点「互动」)" if mob_cs else "%s %s") % [verb, dname], Vector2(center.x + (14.0 if mob_cs else 28.0), pr_d.position.y + 23.0), 14, GOLD, 1, ui, 0)

	# 7b. Persistent Spectator Bar + Takeover (E) + Chunked Fast-Forward (F) when dead!
	if not cs.player_alive and rules.phase not in [CoreDefusalRules.Phase.MATCH_OVER, CoreDefusalRules.Phase.HALFTIME]:
		var sb := cs.current_spectate_bot()
		if not sb.is_empty():
			var sr := Rect2(center.x - 270.0, sz.y - 134.0, 540.0, 46.0)
			hud.draw_rect(sr, Color(INK, 0.92))
			var sc_col := CT_BLUE if bool(sb.is_ct) else T_AMBER
			hud.draw_rect(sr, Color(sc_col, 0.78), false, 1.5)
			var s_wname := String(cs.weapon_cfg(String(sb.weapon_id)).get("name", String(sb.weapon_id)))
			var can_take := int(sb.team) == rules.player_team
			hud.text("观战目标 · %s  |  HP %d  ·  %s   |   我的余额 $%d" % [String(sb.name), ceili(float(sb.hp)), s_wname, int(cs.player_wallet.get("money", 0))], Vector2(center.x, sr.position.y + 18.0), 13, GOLD, 1, ui, 0)
			var ff_lbl := "快进中 (点快进暂停)" if (mob_cs and cs._fast_forwarding) else ("点「快进回合」" if mob_cs else ("快进中 (F暂停)" if cs._fast_forwarding else "按 F 快进"))
			var take_lbl := ("点「接管 Bot」 · " if mob_cs else "[E] 接管该队友  ·  ") if can_take else ""
			hud.text("%s%s  ·  %s" % [take_lbl, "点「切换视角」" if mob_cs else "左/右键切换观战", ff_lbl], Vector2(center.x, sr.position.y + 37.0), 12, MINT if can_take else Color(MILK, 0.84), 1, ui, 0)

	# 7c. Per-Opponent "88 in 3" Damage Breakdown Panel (shown when dead or during ROUND_END!)
	if (not cs.player_alive or rules.phase == CoreDefusalRules.Phase.ROUND_END) and (not cs._round_dmg_given.is_empty() or not cs._round_dmg_taken.is_empty()) and not cs.scoreboard_open and rules.phase != CoreDefusalRules.Phase.MATCH_OVER:
		var lines: Array[String] = []
		for vk in cs._round_dmg_given.keys():
			var rec: Dictionary = cs._round_dmg_given[vk]
			lines.append("造成  %s:  %d 伤害 (%d发%s)" % [String(vk), roundi(float(rec.dmg)), int(rec.hits), " 爆头" if bool(rec.hs) else ""])
		for ak in cs._round_dmg_taken.keys():
			var rec_t: Dictionary = cs._round_dmg_taken[ak]
			lines.append("承受  %s:  %d 伤害 (%d发%s)" % [String(ak), roundi(float(rec_t.dmg)), int(rec_t.hits), " 爆头" if bool(rec_t.hs) else ""])
		var n_show := mini(5, lines.size())
		var dr := Rect2(16.0, sz.y - 102.0 - float(n_show) * 20.0 - 22.0, 296.0, 22.0 + float(n_show) * 20.0)
		hud.draw_rect(dr, Color(INK, 0.90))
		hud.draw_rect(dr, Color(GOLD, 0.55), false, 1.2)
		hud.text("本回合交战伤害明细", Vector2(dr.position.x + 10.0, dr.position.y + 15.0), 11, GOLD, 0, ui, 0)
		for li in n_show:
			var is_g := lines[li].begins_with("造成")
			hud.text(lines[li], Vector2(dr.position.x + 10.0, dr.position.y + 33.0 + float(li) * 19.0), 12, MINT if is_g else Color("ff8a7a"), 0, ui, 0)

	# 7d. Persistent Freeze-Time & Buy-Zone Indicator Pill
	if cs.player_alive and not cs.buy_menu_open and not cs.map_picker_open and (rules.phase == CoreDefusalRules.Phase.FREEZE_BUY or rules.is_live_combat()):
		if rules.phase == CoreDefusalRules.Phase.FREEZE_BUY and cs.round_banner_t <= 0.01:
			var fp := Rect2(center.x - 235.0, 76.0, 470.0, 28.0)
			hud.draw_rect(fp, Color(INK, 0.88))
			hud.draw_rect(fp, Color(GOLD, 0.72), false, 1.2)
			var f_txt := ("准备阶段 %.0fs  ·  右上角可进军械库 / 一键全装 · 点下方跳过" if mob_cs else "准备阶段 %.0fs  ·  [B] 军械库  ·  [F3] 复购  ·  [F4] 一键买枪  ·  [Space] 开战") % maxf(0.0, rules.phase_timer)
			hud.text(f_txt, Vector2(center.x, fp.position.y + 19.0), 12, GOLD, 1, ui, 0)
		elif rules.can_buy() and cs._in_buy_zone():
			var bp := Rect2(sz.x - 222.0, 130.0, 206.0, 24.0) if mob_cs else Rect2(16.0, sz.y - 114.0, 206.0, 24.0)
			hud.draw_rect(bp, Color(0.04, 0.22, 0.16, 0.90))
			hud.draw_rect(bp, Color(MINT, 0.72), false, 1.2)
			hud.text(("购买区生效 · 军械库 (%.0fs)" if mob_cs else "购买区生效 · [B] 购枪 (%.0fs)") % maxf(0.0, rules.buy_window_remaining()), Vector2(bp.position.x + 10.0, bp.position.y + 16.0), 11, MINT, 0, ui, 0)

	# 8. Round / Freeze / Halftime Banner (suppressed during MATCH_OVER & Map Picker so zero overlap!)
	if cs.round_banner_t > 0.01 and not cs.scoreboard_open and not cs.map_picker_open and rules.phase != CoreDefusalRules.Phase.MATCH_OVER:
		var a := clampf(cs.round_banner_t * 2.0, 0.0, 1.0)
		var br := Rect2(center.x - 252.0, 86.0, 504.0, 68.0)
		hud.draw_rect(br, Color(INK, 0.90 * a))
		hud.draw_rect(Rect2(br.position.x, br.position.y, br.size.x, 3.0), Color(cs.round_banner_col, a))
		hud.text(cs.round_banner, Vector2(center.x, br.position.y + 30.0), 22, Color(cs.round_banner_col, a), 1, serif, 0)
		hud.text(cs.round_banner_sub, Vector2(center.x, br.position.y + 54.0), 13, Color(MILK, 0.95 * a), 1, ui, 0)

	# 8b. System Notice Toast (so N mute / +/- sens / L quality give immediate visual feedback in CS!)
	if cs.game and float(cs.game.notice_time) > 0.01 and not String(cs.game.notice).is_empty():
		var nr := Rect2(center.x - 160.0, 162.0, 320.0, 30.0)
		hud.draw_rect(nr, Color(INK, 0.88))
		hud.draw_rect(nr, Color(MINT, 0.65), false, 1.1)
		hud.text(String(cs.game.notice), Vector2(center.x, nr.position.y + 20.0), 13, MINT, 1, ui, 0)

	# 9. Bottom Tactical Status Strip
	_draw_bottom_bars(hud, cs, sz, ui, letters)

	# 10. Interactive F6 Classic Map Picker / B-Key Buy Menu / Tab & Match-Over Scoreboard
	if cs.map_picker_open:
		_draw_map_picker(hud, cs, center, ui, serif, letters)
	elif cs.buy_menu_open:
		_draw_buy_menu(hud, cs, sz, center, ui, serif, letters)
	elif cs.scoreboard_open or rules.phase == CoreDefusalRules.Phase.MATCH_OVER:
		_draw_scoreboard_modal(hud, cs, center, ui, serif, letters)


static func _draw_sniper_scope(hud: Control, cs: CSMatchState, sz: Vector2, center: Vector2) -> void:
	var r := minf(sz.x, sz.y) * 0.405
	if _scope_cache_sz != sz or _scope_polys.is_empty():
		_scope_cache_sz = sz
		_scope_polys.clear()
		var outer_r := sz.length()
		var segs := 64
		for i in segs:
			var a0 := (float(i) / float(segs)) * TAU
			var a1 := (float(i + 1) / float(segs)) * TAU
			var p0 := center + Vector2(cos(a0), sin(a0)) * r
			var p1 := center + Vector2(cos(a1), sin(a1)) * r
			var q1 := center + Vector2(cos(a1), sin(a1)) * outer_r
			var q0 := center + Vector2(cos(a0), sin(a0)) * outer_r
			_scope_polys.append(PackedVector2Array([p0, p1, q1, q0]))
	var black := Color(0.0, 0.0, 0.0, 1.0)
	for poly in _scope_polys:
		hud.draw_colored_polygon(poly, black)
	# Subtle multi-coated optical glass inner chromatic fringe & machined ocular bezel
	hud.draw_arc(center, r - 3.5, 0.0, TAU, 72, Color(0.14, 0.62, 0.72, 0.22), 5.0, true)
	hud.draw_arc(center, r - 1.5, 0.0, TAU, 72, Color(0.92, 0.56, 0.18, 0.14), 2.5, true)
	hud.draw_arc(center, r, 0.0, TAU, 72, Color("1d2b36"), 4.0, true)
	hud.draw_arc(center, r + 3.0, 0.0, TAU, 72, Color("0a1118"), 3.0, true)
	# Dynamic CS2 AWP scope crosshair blur when moving, airborne, or settling into scope!
	var moving_blur := clampf((cs.player_speed - 1.25) / 2.2, 0.0, 1.0) if cs.player_grounded else 1.0
	var settle_blur := clampf(cs._awp_scope_t / 0.13, 0.0, 1.0)
	var blur_f := maxf(moving_blur, settle_blur)
	if blur_f > 0.05:
		var bw := 2.4 + blur_f * 10.0
		var ba := 0.24 + (1.0 - blur_f) * 0.35
		hud.draw_line(Vector2(center.x - r, center.y), Vector2(center.x + r, center.y), Color(0.0, 0.0, 0.0, ba), bw)
		hud.draw_line(Vector2(center.x, center.y - r), Vector2(center.x, center.y + r), Color(0.0, 0.0, 0.0, ba), bw)
	var line_a := lerpf(0.95, 0.42, blur_f)
	hud.draw_line(Vector2(center.x - r, center.y), Vector2(center.x + r, center.y), Color(0, 0, 0, line_a), 1.6)
	hud.draw_line(Vector2(center.x, center.y - r), Vector2(center.x, center.y + r), Color(0, 0, 0, line_a), 1.6)
	for tick in [-3, -2, -1, 1, 2, 3]:
		var off := float(tick) * 32.0
		hud.draw_line(Vector2(center.x + off, center.y - 6.0), Vector2(center.x + off, center.y + 6.0), Color(0, 0, 0, line_a * 0.9), 1.4)
		hud.draw_line(Vector2(center.x - 6.0, center.y + off), Vector2(center.x + 6.0, center.y + off), Color(0, 0, 0, line_a * 0.9), 1.4)
	hud.draw_circle(center, 2.5 if blur_f < 0.2 else 4.0, Color(CRIMSON, lerpf(1.0, 0.45, blur_f)))


static func _draw_top_scoreboard(hud: Control, cs: CSMatchState, center: Vector2, ui: Font, letters: Font) -> void:
	var rules := cs.rules
	var counts := cs.alive_counts()
	var bar := Rect2(center.x - 196.0, 14.0, 392.0, 56.0)
	hud.draw_rect(bar, Color(INK, 0.90))
	hud.draw_rect(Rect2(bar.position.x, bar.position.y, 128.0, 3.0), CT_BLUE)
	hud.draw_rect(Rect2(bar.end.x - 128.0, bar.position.y, 128.0, 3.0), T_AMBER)

	hud.text("CT", Vector2(bar.position.x + 26.0, bar.position.y + 24.0), 13, CT_BLUE, 1, letters, 0)
	hud.text(str(rules.ct_score), Vector2(bar.position.x + 84.0, bar.position.y + 38.0), 28, MILK, 1, letters, 0)
	for i in 5:
		var col := CT_BLUE if i < counts.ct else Color(MILK, 0.16)
		hud.draw_rect(Rect2(bar.position.x + 14.0 + i * 16.0, bar.position.y + 42.0, 12.0, 6.0), col)

	var mid_box := Rect2(center.x - 62.0, bar.position.y + 4.0, 124.0, 48.0)
	hud.draw_rect(mid_box, Color(0.04, 0.09, 0.14, 0.94))
	if rules.bomb_planted:
		var pulse := 0.55 + 0.45 * absf(sin(rules.bomb_timer * 6.5))
		hud.text("C4 · %s" % rules.bomb_site, Vector2(center.x, bar.position.y + 26.0), 16, Color(CRIMSON, pulse), 1, letters, 0)
		hud.text("%04.1fs" % maxf(0.0, rules.bomb_timer), Vector2(center.x, bar.position.y + 45.0), 13, GOLD, 1, letters, 0)
	else:
		var secs := maxi(0, ceili(rules.phase_timer))
		var t_str := "%d:%02d" % [secs / 60, secs % 60]
		var lbl := "BUY" if rules.phase == CoreDefusalRules.Phase.FREEZE_BUY else ("HALF" if rules.phase == CoreDefusalRules.Phase.HALFTIME else ("R%d" % rules.round_num))
		hud.text(t_str, Vector2(center.x, bar.position.y + 30.0), 20, GOLD if rules.phase in [CoreDefusalRules.Phase.FREEZE_BUY, CoreDefusalRules.Phase.HALFTIME] else MILK, 1, letters, 0)
		hud.text(lbl, Vector2(center.x, bar.position.y + 47.0), 12, Color(MILK, 0.80), 1, ui, 0)

	hud.text("T", Vector2(bar.end.x - 26.0, bar.position.y + 24.0), 13, T_AMBER, 1, letters, 0)
	hud.text(str(rules.t_score), Vector2(bar.end.x - 84.0, bar.position.y + 38.0), 28, MILK, 1, letters, 0)
	for i in 5:
		var col := T_AMBER if i < counts.t else Color(MILK, 0.16)
		hud.draw_rect(Rect2(bar.end.x - 94.0 + i * 16.0, bar.position.y + 42.0, 12.0, 6.0), col)


static func _draw_tactical_radar(hud: Control, cs: CSMatchState, ui: Font) -> void:
	# Safe-area cutout inset so notch/punch-hole phones never crop radar, killfeed, or HP/Ammo!
	var sx := 16.0
	if OS.has_feature("mobile"):
		var win_sz := DisplayServer.window_get_size()
		if win_sz.x > 0 and win_sz.y > 0 and hud.size.x > 10.0:
			var sa := DisplayServer.get_display_safe_area()
			var inset_x := maxf(maxf(0.0, float(sa.position.x)), maxf(0.0, float(win_sz.x - sa.end.x))) * (hud.size.x / float(win_sz.x))
			sx = maxf(16.0, roundf(minf(inset_x, 78.0) + 8.0))
	var box := Rect2(sx, 16.0, 172.0, 172.0)
	CSHudArt.draw_stylized_radar(hud, cs, box, ui)
	var m_center := box.get_center()
	var scale_m := 1.60

	var origin: Vector3 = cs.map_data.get("origin", Vector3.ZERO)
	for sc in cs.smoke_clouds:
		var sp: Vector3 = sc.pos - origin
		hud.draw_circle(m_center + Vector2(sp.x, sp.z) * scale_m, 4.4 * scale_m, Color(0.86, 0.92, 0.96, 0.62))
	for fp in cs.fire_pools:
		var fpos: Vector3 = fp.pos - origin
		hud.draw_circle(m_center + Vector2(fpos.x, fpos.z) * scale_m, float(fp.radius) * scale_m, Color(1.0, 0.44, 0.12, 0.50))

	# Authentic LOS-Only Radar: allies always visible; enemies ONLY visible when genuinely spotted by player/teammate!
	for b in cs.bots:
		if not bool(b.alive): continue
		var same := int(b.team) == cs.rules.player_team
		if not same and float(b.get("spotted_t", 0.0)) <= 0.0:
			continue
		var bp := m_center + Vector2(b.local_xz) * scale_m
		hud.draw_circle(bp, 4.2, Color(INK, 0.85))
		hud.draw_circle(bp, 3.2, CT_BLUE if same else CRIMSON)

	# Brief audio gunfire radar pings for unsuppressed enemy shots (authentic CS sound intel!)
	for gp in cs.gunfire_pings:
		if int(gp.team) == cs.rules.player_team: continue
		var gpos := m_center + Vector2(gp.xz) * scale_m
		var ga := clampf(float(gp.t) / 1.15, 0.0, 1.0)
		hud.draw_arc(gpos, lerpf(8.5, 4.0, ga), 0.0, TAU, 14, Color(T_AMBER, ga * 0.82), 1.6, true)

	if cs.rules.bomb_planted:
		var bp3 := cs.rules.bomb_pos - origin
		hud.draw_circle(m_center + Vector2(bp3.x, bp3.z) * scale_m, 5.2, GOLD)
	else:
		var dc4 := CSDrops.dropped_c4_entry(cs)
		if not dc4.is_empty() and (cs.rules.player_team == CoreDefusalRules.Team.T or bool(dc4.get("spotted_by_ct", false))):
			var dpos := m_center + Vector2(dc4.local_xz) * scale_m
			hud.draw_rect(Rect2(dpos - Vector2(4.5, 4.5), Vector2(9.0, 9.0)), T_AMBER)
			hud.draw_rect(Rect2(dpos - Vector2(4.5, 4.5), Vector2(9.0, 9.0)), GOLD, false, 1.4)

	if cs.player_alive:
		var pp := m_center + cs.player_local_xz * scale_m
		var fwd := Vector2(-sin(cs.player_yaw), -cos(cs.player_yaw))
		var cone_l := pp + fwd.rotated(-0.56) * 24.0
		var cone_r := pp + fwd.rotated(0.56) * 24.0
		hud.draw_colored_polygon(PackedVector2Array([pp, cone_l, cone_r]), Color(MINT, 0.22))
		hud.draw_circle(pp, 4.4, MINT)
		hud.draw_line(pp, pp + fwd * 12.0, MINT, 2.2)

	var loc_rect := Rect2(box.position.x, box.end.y + 4.0, box.size.x, 26.0)
	hud.draw_rect(loc_rect, Color(INK, 0.88))
	hud.draw_rect(loc_rect, Color(GOLD, 0.42), false, 1.0)
	hud.text(CSMapBuilder.callout_at(cs.player_local_xz, cs.map_data), loc_rect.get_center() + Vector2(0, 5), 12, GOLD, 1, ui, 0)
	var mp_rect := Rect2(box.position.x, loc_rect.end.y + 3.0, box.size.x, 22.0)
	hud.draw_rect(mp_rect, Color(INK, 0.84))
	hud.draw_rect(mp_rect, Color(CT_BLUE, 0.40), false, 1.0)
	var is_mob_r: bool = cs.game != null and cs.game.is_mobile_ui()
	var mp_lbl := ("%s · 点左上「换图」" if is_mob_r else "%s · F6 换图/切阵营") % String(cs.map_data.get("name_cn", cs.current_map_id))
	hud.text(mp_lbl, mp_rect.get_center() + Vector2(0, 4), 11, Color(MILK, 0.90), 1, ui, 0)
	var net_r: Variant = cs.get_lan_net(false) if cs.has_method("get_lan_net") else null
	if net_r != null and bool(net_r.is_active()):
		var lan_p := Rect2(box.position.x, mp_rect.end.y + 3.0, box.size.x, 22.0)
		var lan_col := MINT if bool(net_r.is_connected_session()) else GOLD
		hud.draw_rect(lan_p, Color(INK, 0.88))
		hud.draw_rect(lan_p, Color(lan_col, 0.65), false, 1.1)
		hud.text(String(net_r.status_label()), lan_p.get_center() + Vector2(0, 4), 11, lan_col, 1, ui, 0)


static func _draw_kill_feed(hud: Control, cs: CSMatchState, sz: Vector2, ui: Font) -> void:
	for i in cs.kill_feed.size():
		var kf: Dictionary = cs.kill_feed[i]
		var is_hs := bool(kf.hs)
		var is_wb := bool(kf.get("wb", false))
		var killer_s := String(kf.killer)
		var victim_s := String(kf.victim)
		var kw := ui.get_string_size(killer_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		var vw := ui.get_string_size(victim_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		var icon_w := 36.0 + (22.0 if is_hs else 0.0) + (22.0 if is_wb else 0.0)
		var w := maxf(212.0, kw + vw + icon_w + 36.0)
		var r := Rect2(sz.x - w - 16.0, 18.0 + i * 31.0, w, 27.0)
		hud.draw_rect(r, Color(INK, 0.88))
		var k_col := CT_BLUE if int(kf.team) == CoreDefusalRules.Team.CT else T_AMBER
		var v_col := T_AMBER if int(kf.team) == CoreDefusalRules.Team.CT else CT_BLUE
		hud.draw_rect(Rect2(r.end.x - 3.5, r.position.y, 3.5, r.size.y), CRIMSON if is_hs else k_col)
		if is_hs:
			hud.draw_rect(r, Color(CRIMSON, 0.45), false, 1.0)
		var cy := r.position.y + r.size.y * 0.5
		hud.text(victim_s, Vector2(r.end.x - 10.0, r.position.y + 18.0), 13, v_col, 2, ui, 0)
		var cursor_x := r.end.x - 18.0 - vw
		var badge_w := CSHudArt.draw_killfeed_icons(hud, cursor_x, cy, is_hs, is_wb, CRIMSON)
		cursor_x -= badge_w
		var wid := CSHudArt.weapon_id_from_label(String(kf.weapon))
		CSHudArt.draw_weapon_icon(hud, wid, Rect2(cursor_x - 36.0, r.position.y + 4.0, 34.0, 19.0), GOLD if is_hs else MILK)
		cursor_x -= 42.0
		hud.text(killer_s, Vector2(cursor_x, r.position.y + 18.0), 13, k_col, 2, ui, 0)


static func _draw_dynamic_crosshair(hud: Control, cs: CSMatchState, center: Vector2) -> void:
	## Supports 3 Competitive Crosshair Modes (0=Follow-Recoil, 1=Classic Dynamic, 2=Static) + 5 Colors!
	var ch_c := center
	if cs.crosshair_mode == 0 and is_instance_valid(cs.fp_cam) and (cs.spray_shots > 0 or cs.recoil_vis.length_squared() > 0.00001):
		var wcfg := cs.weapon_cfg(cs.active_weapon_id)
		var next_k := CoreTacticalBallistics.spray_offset_deg(wcfg, cs.spray_shots)
		var ab := cs._aim_basis()
		var dir_next := (-ab.z + ab.x * sin(deg_to_rad(next_k.x)) + ab.y * sin(deg_to_rad(next_k.y))).normalized()
		var aim_world := cs._player_eye_world() + dir_next * 60.0
		if not cs.fp_cam.is_position_behind(aim_world):
			var proj := cs.fp_cam.unproject_position(aim_world)
			var vp_sz := cs.fp_cam.get_viewport().get_visible_rect().size
			if vp_sz.x > 1.0 and vp_sz.y > 1.0:
				ch_c = Vector2(proj.x * (hud.size.x / vp_sz.x), proj.y * (hud.size.y / vp_sz.y))
	var gap := 4.5 if cs.crosshair_mode == 2 else clampf(4.0 + cs.live_spread_rad * 320.0, 4.0, 34.0)
	var arm := 9.0
	var crisp := CoreTacticalBallistics.is_counter_strafed(cs.player_speed, cs.player_grounded, cs.player_crouching)
	var base_c: Color = CSMatchMeta.CROSSHAIR_COLORS[clampi(cs.crosshair_color_idx, 0, CSMatchMeta.CROSSHAIR_COLORS.size() - 1)]
	var col := base_c if crisp else Color(base_c, 0.80)
	var out_col := Color(0.02, 0.05, 0.08, 0.90)
	for seg in [
		[ch_c + Vector2(-gap - arm, 0), ch_c + Vector2(-gap, 0)],
		[ch_c + Vector2(gap, 0), ch_c + Vector2(gap + arm, 0)],
		[ch_c + Vector2(0, -gap - arm), ch_c + Vector2(0, -gap)],
		[ch_c + Vector2(0, gap), ch_c + Vector2(0, gap + arm)],
	]:
		hud.draw_line(seg[0], seg[1], out_col, 4.0)
		hud.draw_line(seg[0], seg[1], col, 2.0)
	hud.draw_circle(ch_c, 2.6, out_col)
	hud.draw_circle(ch_c, 1.5, col)
	if cs.hitmarker_t > 0.01:
		var hf := clampf(cs.hitmarker_t / 0.28, 0.0, 1.0)
		var pop := (1.0 - hf) * 4.5
		var inner := 4.5 + pop * 0.45
		var outer := 12.5 + hf * 5.0
		var hc := Color(CRIMSON if (cs.hitmarker_hs or cs.hitmarker_kill) else GOLD, clampf(hf * 1.4, 0.0, 1.0))
		for s in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			hud.draw_line(ch_c + s * inner, ch_c + s * outer, Color(out_col, hc.a), 4.2)
			hud.draw_line(ch_c + s * inner, ch_c + s * outer, hc, 2.4)
			if cs.hitmarker_hs:
				hud.draw_line(ch_c + s * (outer + 2.5), ch_c + s * (outer + 7.0), Color(out_col, hc.a), 3.6)
				hud.draw_line(ch_c + s * (outer + 2.5), ch_c + s * (outer + 7.0), Color(GOLD, hc.a), 1.8)
		if cs.hitmarker_kill:
			hud.draw_arc(ch_c, 15.0 + (1.0 - hf) * 7.0, 0.0, TAU, 24, Color(CRIMSON if cs.hitmarker_hs else GOLD, hc.a * 0.85), 1.8, true)
	if cs.reload_t > 0.01 and cs.reload_total > 0.01:
		var r_frac := clampf(1.0 - cs.reload_t / cs.reload_total, 0.0, 1.0)
		hud.draw_arc(center, 22.0, 0.0, TAU, 32, Color(INK, 0.72), 4.5, true)
		hud.draw_arc(center, 22.0, -PI * 0.5, -PI * 0.5 + TAU * r_frac, 32, GOLD, 2.6, true)
		hud.text("%.1fs" % cs.reload_t, center + Vector2(0.0, 38.0), 12, GOLD, 1, hud.letters, 1)


static func _draw_kill_emblem(hud: Control, cs: CSMatchState, sz: Vector2, center: Vector2, ui: Font, letters: Font) -> void:
	## Esports multi-kill emblem with scaling chevron wings (1..5 kills), positioned cleanly above C4 prompt!
	var a := clampf(cs._kill_emblem_t * 1.4, 0.0, 1.0)
	var pop := 1.0 + maxf(0.0, cs._kill_emblem_t - 1.85) * 1.2
	var p := Vector2(center.x, sz.y - 196.0)
	var k_n := clampi(cs._kill_emblem_n, 1, 5)
	var col := Color("ff3a5c") if k_n >= 5 else (CRIMSON if (cs._kill_emblem_hs or k_n >= 4) else GOLD)
	var pill := Rect2(p.x - 124.0, p.y - 26.0, 248.0, 56.0)
	hud.draw_rect(pill, Color(INK, 0.80 * a))
	hud.draw_rect(Rect2(pill.position.x, pill.position.y, pill.size.x, 2.2), Color(col, 0.92 * a))
	hud.draw_rect(pill, Color(col, 0.36 * a), false, 1.0)
	# Animated flanking multi-kill wings (1 chevron per kill up to 3 on each side!)
	var wing_cnt := mini(3, k_n)
	for wi in wing_cnt:
		var ox := 130.0 + float(wi) * 11.0
		var wy := 12.0 - float(wi) * 2.5
		var wa := (0.90 - float(wi) * 0.22) * a
		hud.draw_polyline(PackedVector2Array([p + Vector2(-ox, -wy), p + Vector2(-ox - 7.0, 2.0), p + Vector2(-ox, wy)]), Color(col, wa), 2.2, true)
		hud.draw_polyline(PackedVector2Array([p + Vector2(ox, -wy), p + Vector2(ox + 7.0, 2.0), p + Vector2(ox, wy)]), Color(col, wa), 2.2, true)
	var r := 14.0 * pop
	var dp := p + Vector2(-88.0, 2.0)
	var diamond := PackedVector2Array([dp + Vector2(0, -r), dp + Vector2(r, 0), dp + Vector2(0, r), dp + Vector2(-r, 0)])
	hud.draw_colored_polygon(diamond, Color(INK, 0.92 * a))
	hud.draw_polyline(PackedVector2Array([diamond[0], diamond[1], diamond[2], diamond[3], diamond[0]]), Color(col, 0.96 * a), 2.2, true)
	hud.draw_circle(dp, 5.2 * pop, Color(col, 0.94 * a))
	var streak_names: Array[String] = ["", "KILL", "DOUBLE KILL", "TRIPLE KILL", "QUADRA KILL", "ACE!"]
	var sn: String = streak_names[k_n]
	var tag: String = ("HEADSHOT · " if cs._kill_emblem_hs else "") + sn
	hud.text(tag, p + Vector2(14.0, -2.0), 13, Color(col, a), 1, letters, 1)
	var sub_k := "%d 连杀" % cs._kill_emblem_n if cs._kill_emblem_n >= 2 else "精准击杀"
	hud.text(sub_k, p + Vector2(14.0, 18.0), 12, Color(MILK, a), 1, ui, 1)


static func _draw_progress_bar(hud: Control, pos: Vector2, frac: float, label: String, rem_sec: float, col: Color, ui: Font, letters: Font) -> void:
	var f := clampf(frac, 0.0, 1.0)
	hud.draw_circle(pos, 32.0, Color(INK, 0.86))
	hud.draw_arc(pos, 29.0, 0.0, TAU, 40, Color(MILK, 0.16), 5.0, true)
	hud.draw_arc(pos, 29.0, -PI * 0.5, -PI * 0.5 + TAU * f, 40, col, 4.5, true)
	hud.text("%.1fs" % rem_sec, pos + Vector2(0.0, 5.0), 14, MILK, 1, letters, 1)
	var pill := Rect2(pos.x - 104.0, pos.y + 38.0, 208.0, 26.0)
	hud.draw_rect(pill, Color(INK, 0.88))
	hud.draw_rect(pill, Color(col, 0.72), false, 1.2)
	hud.text(label, Vector2(pos.x, pill.position.y + 18.0), 13, MILK, 1, ui, 0)


static func _draw_bottom_bars(hud: Control, cs: CSMatchState, sz: Vector2, ui: Font, letters: Font) -> void:
	var mob_cs: bool = cs.game != null and cs.game.is_mobile_ui()
	var compact := mob_cs or sz.x < 1180.0
	var sx_b := 16.0
	if OS.has_feature("mobile"):
		var win_sz := DisplayServer.window_get_size()
		if win_sz.x > 0 and win_sz.y > 0 and sz.x > 10.0:
			var sa := DisplayServer.get_display_safe_area()
			var inset_x := maxf(maxf(0.0, float(sa.position.x)), maxf(0.0, float(win_sz.x - sa.end.x))) * (sz.x / float(win_sz.x))
			sx_b = maxf(16.0, roundf(minf(inset_x, 78.0) + 8.0))
	var spec := {} if cs.player_alive else cs.current_spectate_bot()
	var show_hp: float = cs.player_hp if cs.player_alive else float(spec.get("hp", 0.0))
	var show_w: Dictionary = cs.player_wallet if cs.player_alive else (spec.get("wallet", cs.player_wallet) as Dictionary)
	var bl := Rect2(sx_b, sz.y - 76.0, 248.0, 60.0) if compact else Rect2(sx_b, sz.y - 82.0, 316.0, 66.0)
	hud.draw_rect(bl, Color(INK, 0.92))
	var team_col := CT_BLUE if cs.rules.player_team == CoreDefusalRules.Team.CT else T_AMBER
	hud.draw_rect(Rect2(bl.position.x, bl.position.y, 4.0, bl.size.y), team_col)
	var hp_col := MINT if show_hp > 35.0 else CRIMSON
	hud.text("HP %3d" % ceili(show_hp), Vector2(bl.position.x + 14.0, bl.position.y + (34.0 if compact else 38.0)), 21 if compact else 25, hp_col, 0, letters, 0)
	# Crisp esports HP fill bar under health readout
	var hp_bar := Rect2(bl.position.x + 14.0, bl.position.y + (44.0 if compact else 49.0), 78.0 if compact else 102.0, 5.0)
	hud.draw_rect(hp_bar, Color(MILK, 0.14))
	hud.draw_rect(Rect2(hp_bar.position, Vector2(hp_bar.size.x * clampf(show_hp / 100.0, 0.0, 1.0), hp_bar.size.y)), hp_col)
	var has_helm := bool(show_w.get("helmet", false))
	var arm_v := roundi(float(show_w.get("armor", 0.0)))
	var arm_x := bl.position.x + (102.0 if compact else 128.0)
	CSHudArt.draw_weapon_icon(hud, "kevlar_helmet" if has_helm else "kevlar", Rect2(arm_x, bl.position.y + 10.0, 22.0, 18.0), CT_BLUE if arm_v > 0 else Color(MILK, 0.25))
	hud.text("%d" % arm_v, Vector2(arm_x + 26.0, bl.position.y + 24.0), 13 if compact else 14, CT_BLUE if arm_v > 0 else Color(MILK, 0.45), 0, letters, 0)
	hud.text("$%d" % int(cs.player_wallet.get("money", 0)), Vector2(arm_x + 2.0, bl.position.y + (48.0 if compact else 52.0)), 17 if compact else 20, GOLD, 0, letters, 0)
	hud.text("K %d / D %d" % [cs.player_kills, cs.player_deaths], Vector2(bl.end.x - 10.0, bl.position.y + (36.0 if compact else 40.0)), 12 if compact else 14, Color(MILK, 0.92), 2, ui, 0)

	var br := Rect2(sz.x - sx_b - 296.0, sz.y - 76.0, 296.0, 60.0) if compact else Rect2(sz.x - sx_b - 406.0, sz.y - 82.0, 406.0, 66.0)
	hud.draw_rect(br, Color(INK, 0.92))
	hud.draw_rect(Rect2(br.end.x - 4.0, br.position.y, 4.0, br.size.y), GOLD)
	var util_names := {"he": "高爆破片手雷", "flash": "闪光震撼弹", "smoke": "战术烟雾弹", "molo": "战术燃烧弹", "c4": "C4 定时炸弹"}
	var wid_show := cs.active_weapon_id if cs.player_alive else String(spec.get("weapon_id", cs.active_weapon_id))
	var wname: String = String(util_names[wid_show]) if util_names.has(wid_show) else String(cs.weapon_cfg(wid_show).get("name", wid_show))
	var burst_s := " [三连发]" if (cs.player_alive and bool(cs._burst_modes.get(wid_show, false))) else ""
	var st_k := int(cs.game.progress.cs_stattrak.get(wid_show, 0)) if (cs.game and cs.game.progress and cs.player_alive and cs.active_slot in [1, 2]) else 0
	var st_s := ("  ·  ST™ %03d" % st_k) if st_k > 0 else ""
	CSHudArt.draw_weapon_icon(hud, wid_show, Rect2(br.position.x + 12.0, br.position.y + 6.0, 42.0, 22.0), GOLD if cs.active_slot == 1 else MILK)
	hud.text(wname + burst_s + st_s, Vector2(br.position.x + 60.0, br.position.y + 23.0), 14, MILK, 0, ui, 0)
	# Crisp Vector Grenade / Utility Strip ([4]HE [5]Flash [6]Smoke [7]Molo [8]C4)
	var u_specs := [
		["4", "he",    int(show_w.get("he", 0)),    T_AMBER, 4],
		["5", "flash", int(show_w.get("flash", 0)), GOLD,    5],
		["6", "smoke", int(show_w.get("smoke", 0)), CT_BLUE, 6],
		["7", "molo",  int(show_w.get("molo", 0)),  Color("ff7832"), 7],
	]
	var ux := br.position.x + 12.0
	var uy := br.position.y + 34.0
	for us in u_specs:
		var cnt: int = int(us[2])
		var act_u := cs.player_alive and cs.active_slot == int(us[4])
		var ur := Rect2(ux, uy, 46.0, 24.0)
		hud.draw_rect(ur, Color(us[3], 0.24) if act_u else Color(0.05, 0.11, 0.17, 0.85))
		hud.draw_rect(ur, us[3] if (act_u or cnt > 0) else Color(MILK, 0.16), false, 1.2 if act_u else 0.9)
		hud.text(String(us[0]), Vector2(ur.position.x + 5.0, ur.position.y + 16.0), 11, us[3] if cnt > 0 else Color(MILK, 0.35), 0, letters, 0)
		CSHudArt.draw_weapon_icon(hud, String(us[1]), Rect2(ur.position.x + 15.0, ur.position.y + 2.0, 18.0, 20.0), us[3] if cnt > 0 else Color(MILK, 0.24))
		if cnt > 1:
			hud.text("x%d" % cnt, Vector2(ur.end.x - 3.0, ur.position.y + 17.0), 10, GOLD, 2, letters, 0)
		ux += 50.0
	if cs.player_alive and cs.player_has_c4:
		var c4r := Rect2(ux, uy, 56.0, 24.0)
		var act_c4 := cs.active_slot == 8
		hud.draw_rect(c4r, Color(GOLD, 0.26) if act_c4 else Color(0.14, 0.10, 0.05, 0.88))
		hud.draw_rect(c4r, GOLD, false, 1.3)
		CSHudArt.draw_weapon_icon(hud, "c4", Rect2(c4r.position.x + 4.0, c4r.position.y + 2.0, 20.0, 20.0), GOLD)
		hud.text("8 C4", Vector2(c4r.end.x - 5.0, c4r.position.y + 16.0), 11, GOLD, 2, letters, 0)
	else:
		if not compact:
			hud.text("军械库 · 丢枪 · 切道具" if mob_cs else "B买枪 · G丢枪 · Z/X指令", Vector2(ux + 4.0, uy + 16.0), 11, Color(MILK, 0.84), 0, ui, 0)
	if cs.player_alive and cs.active_slot in [1, 2]:
		var mag := int(cs.ammo_mag.get(cs.active_weapon_id, 0))
		var res := int(cs.ammo_reserve.get(cs.active_weapon_id, 0))
		var cap := maxi(1, int(cs.weapon_cfg(cs.active_weapon_id).get("mag_size", 12)))
		var low := mag <= maxi(3, cap / 4)
		var pulse_a := (0.65 + 0.35 * absf(sin(float(Time.get_ticks_msec()) * 0.012))) if low else 1.0
		var ammo_s := "换弹..." if cs.reload_t > 0.0 else ("%d / %d" % [mag, res])
		hud.text(ammo_s, Vector2(br.end.x - 14.0, br.position.y + 26.0), 20 if compact else 23, Color(CRIMSON, pulse_a) if low else GOLD, 2, letters, 0)
		var bar_w := 74.0 if compact else 86.0
		var bar_r := Rect2(br.end.x - 14.0 - bar_w, br.position.y + 32.0, bar_w, 3.0)
		hud.draw_rect(bar_r, Color(MILK, 0.14))
		hud.draw_rect(Rect2(bar_r.position, Vector2(bar_w * clampf(float(mag) / float(cap), 0.0, 1.0), 3.0)), CRIMSON if low else GOLD)
		if low:
			hud.draw_rect(br, Color(CRIMSON, 0.52 * pulse_a), false, 1.5)
		if mag == 0 and cs.reload_t <= 0.0 and res > 0:
			hud.text("点「换弹」" if mob_cs else "按 R 换弹", Vector2(br.end.x - 14.0, br.position.y - 8.0), 13, Color(CRIMSON, pulse_a), 2, ui, 1)
	# Subtle C4 <10s red edge heartbeat vignette during urgent defusal countdown
	if cs.rules.bomb_planted and cs.rules.is_bomb_active() and cs.rules.bomb_timer <= 10.0:
		var hb_a := (0.14 + 0.14 * absf(sin(float(Time.get_ticks_msec()) * 0.011))) * clampf(1.0 - cs.rules.bomb_timer / 10.5, 0.25, 1.0)
		hud.draw_rect(Rect2(0.0, 0.0, sz.x, 7.0), Color(CRIMSON, hb_a))
		hud.draw_rect(Rect2(0.0, sz.y - 7.0, sz.x, 7.0), Color(CRIMSON, hb_a))


static func _draw_buy_menu(hud: Control, cs: CSMatchState, _sz: Vector2, center: Vector2, ui: Font, serif: Font, letters: Font) -> void:
	_buy_rects.clear()
	var mob_bm: bool = cs.game != null and cs.game.is_mobile_ui()
	var is_ct := cs.rules.player_team == CoreDefusalRules.Team.CT
	var panel := Rect2(center.x - 376.0, center.y - 266.0, 752.0, 532.0)
	hud.draw_rect(panel, Color(INK, 0.96))
	hud.draw_rect(panel, Color(CT_BLUE if is_ct else T_AMBER, 0.85), false, 2.0)
	var side_lbl := "反恐精英 · CT" if is_ct else "爆破小队 · T"
	hud.text("军械库 · %s (%s)" % [String(cs.map_data.get("name_cn", "")), side_lbl], Vector2(panel.position.x + 24.0, panel.position.y + 34.0), 22, MILK, 0, serif, 0)
	var bm_close_r := Rect2(panel.end.x - (56.0 if mob_bm else 42.0), panel.position.y + 8.0, 48.0 if mob_bm else 32.0, 42.0 if mob_bm else 30.0)
	hud.draw_rect(bm_close_r, Color(CRIMSON, 0.22))
	hud.draw_rect(bm_close_r, Color(CRIMSON, 0.72), false, 1.2)
	hud.text("✕", bm_close_r.get_center() + Vector2(0.0, 5.0), 15, MILK, 1, ui, 0)
	_buy_rects.append({"rect": bm_close_r, "id": "__close__"})
	hud.text("可用资金  $%d" % int(cs.player_wallet.get("money", 0)), Vector2(bm_close_r.position.x - 14.0, panel.position.y + 34.0), 22, GOLD, 2, letters, 0)

	hud.text("阵营枪械库" if mob_bm else "阵营枪械库 (1-6)", Vector2(panel.position.x + 24.0, panel.position.y + 58.0), 13, CT_BLUE if is_ct else T_AMBER, 0, ui, 0)
	var u_cnt := CoreTacticalEconomy.total_utility_count(cs.player_wallet)
	hud.text(("护甲 · 拆弹 · 投掷物 %d/4" if mob_bm else "护甲 · 拆弹 · 投掷物 %d/4 (数字键无WASD冲突)") % u_cnt, Vector2(panel.position.x + 386.0, panel.position.y + 58.0), 13, GOLD, 0, ui, 0)

	var left_items := [
		["1", "usp",   "USP-T 消音手枪", 200],
		["2", "deagle","苍隼沙鹰 · 穿甲爆头", 700],
		["3", "mp9",   "MP9-X 微冲 · 高赏金", 1250],
		["4", "famas", "FAMAS · 三连发", 2050],
		["5", "m4a1",  "M4A1-S 消音步枪", 2900],
		["6", "awp",   "AWP 光矛狙击枪", 4750],
	] if is_ct else [
		["1", "glock", "Glock-18 · 三连发", 200],
		["2", "deagle","苍隼沙鹰 · 穿甲爆头", 700],
		["3", "mp9",   "MP9-X 微冲 · 高赏金", 1250],
		["4", "galil", "Galil-AR · 35发强起", 1800],
		["5", "ak47",  "AK-47 苍穹 (1枪头)", 2700],
		["6", "awp",   "AWP 光矛狙击枪", 4750],
	]
	var has_full_kev := float(cs.player_wallet.get("armor", 0.0)) >= 99.5
	var has_helm := bool(cs.player_wallet.get("helmet", false))
	var helm_cost := 350 if (has_full_kev and not has_helm) else (650 if (has_helm and not has_full_kev) else 1000)
	var right_items := [
		["F1", "kevlar", "防弹衣 (Kevlar)", 650],
		["7", "kevlar_helmet", "防弹衣 + 头盔" if not has_full_kev else "升级战术头盔", helm_cost],
		["F2", "defuse_kit", "CT 拆弹器 (5秒拆)" if is_ct else "拆弹器 (仅限 CT)", 400],
		["8", "smoke", "战术烟雾弹 (%d/1)" % int(cs.player_wallet.get("smoke", 0)), 300],
		["9", "flash", "闪光震撼弹 (%d/2)" % int(cs.player_wallet.get("flash", 0)), 200],
		["0", "he", "高爆手雷 (%d/1)" % int(cs.player_wallet.get("he", 0)), 300],
		["M", "incendiary" if is_ct else "molotov", ("燃烧弹 (%d/1)" if is_ct else "燃烧瓶 (%d/1)") % int(cs.player_wallet.get("molo", 0)), 500 if is_ct else 400],
		["F4", "__quick__", "智能一键配装", 0],
	]
	var mouse := hud.get_local_mouse_position()
	var money := int(cs.player_wallet.get("money", 0))
	var prim := String(cs.player_wallet.get("primary", ""))
	var sec := String(cs.player_wallet.get("secondary", ""))

	for col_idx in 2:
		var arr: Array = left_items if col_idx == 0 else right_items
		var col_x := panel.position.x + 24.0 + col_idx * 362.0
		var row_h := 48.0 if col_idx == 1 else 54.0
		var card_h := 42.0 if col_idx == 1 else 46.0
		for row_i in arr.size():
			var it: Array = arr[row_i]
			var item_id := String(it[1])
			var cost := int(it[3])
			var locked := (item_id == "defuse_kit" and not is_ct)
			var owned := (item_id == prim or item_id == sec) or (item_id == "defuse_kit" and bool(cs.player_wallet.get("defuse_kit", false))) \
				or (item_id == "kevlar" and has_full_kev) or (item_id == "kevlar_helmet" and has_full_kev and has_helm) \
				or (item_id == "he" and int(cs.player_wallet.get("he", 0)) >= 1) or (item_id == "flash" and int(cs.player_wallet.get("flash", 0)) >= 2) \
				or (item_id == "smoke" and int(cs.player_wallet.get("smoke", 0)) >= 1) or (item_id in ["molotov", "incendiary"] and int(cs.player_wallet.get("molo", 0)) >= 1)
			var card := Rect2(col_x, panel.position.y + 70.0 + row_i * row_h, 342.0, card_h)
			var can_afford := (not locked) and money >= cost
			var hov := (not locked) and card.has_point(mouse)
			hud.draw_rect(card, Color(0.11, 0.24, 0.35, 0.95) if hov else (Color(0.08, 0.20, 0.26, 0.92) if owned else Color(0.06, 0.14, 0.21, 0.92)))
			hud.draw_rect(card, GOLD if hov else (MINT if owned else (Color(MINT, 0.45) if can_afford else Color(CRIMSON, 0.30))), false, 1.3)
			var icon_col := GOLD if hov else (MINT if owned else (MILK if can_afford else Color(MILK, 0.36)))
			var k_col := GOLD if hov else (MINT if owned else (CT_BLUE if is_ct else T_AMBER))
			var kw_used := CSHudArt.draw_keycap(hud, Vector2(card.position.x + 8.0, card.get_center().y), String(it[0]), k_col, letters)
			var icon_w := 44.0 if col_idx == 0 else 28.0
			var icon_r := Rect2(card.position.x + 8.0 + kw_used, card.position.y + 6.0, icon_w, card_h - 12.0)
			CSHudArt.draw_weapon_icon(hud, item_id, icon_r, icon_col)
			hud.text(String(it[2]), Vector2(icon_r.end.x + 8.0, card.position.y + card_h * 0.64), 12 if col_idx == 0 else 13, MILK if (can_afford or owned) else Color(MILK, 0.42), 0, ui, 0)
			var p_txt := "仅CT" if locked else ("已满" if owned else ("SMART" if cost == 0 else ("$%d" % cost)))
			hud.text(p_txt, Vector2(card.end.x - 11.0, card.position.y + card_h * 0.64), 13, Color(MILK, 0.40) if locked else (MINT if owned else (GOLD if can_afford else CRIMSON)), 2, letters if (not owned and not locked) else ui, 0)
			if not locked:
				_buy_rects.append({"rect": card, "id": item_id})

	# Clean Refund (RMB / Backspace) + Rebuy Previous (F3) Action Strip (ZERO mid-match map-wipe trap!)
	var row6_y := panel.position.y + 70.0 + 6.0 * 54.0 + 12.0
	var r_ref := Rect2(panel.position.x + 24.0, row6_y, 166.0, 46.0)
	var r_reb := Rect2(panel.position.x + 198.0, row6_y, 168.0, 46.0)
	var can_ref := not cs._round_purchases.is_empty()
	var hov_ref := can_ref and r_ref.has_point(mouse)
	hud.draw_rect(r_ref, Color(0.24, 0.12, 0.14, 0.94) if hov_ref else Color(0.06, 0.12, 0.18, 0.92))
	hud.draw_rect(r_ref, GOLD if hov_ref else (CRIMSON if can_ref else Color(MILK, 0.18)), false, 1.3)
	var is_mob_b: bool = cs.game != null and cs.game.is_mobile_ui()
	hud.text("点击退款" if is_mob_b else "右键 / 退格 · 退款", r_ref.get_center() + Vector2(0, 5), 13, MILK if can_ref else Color(MILK, 0.42), 1, ui, 0)
	if can_ref: _buy_rects.append({"rect": r_ref, "id": "__refund__"})
	var hov_reb := r_reb.has_point(mouse)
	hud.draw_rect(r_reb, Color(0.10, 0.24, 0.30, 0.94) if hov_reb else Color(0.06, 0.14, 0.21, 0.92))
	hud.draw_rect(r_reb, GOLD if hov_reb else Color(MINT, 0.55), false, 1.3)
	hud.text("复购上一局" if is_mob_b else "[F3] 复购上一局", r_reb.get_center() + Vector2(0, 5), 13, MINT, 1, ui, 0)
	_buy_rects.append({"rect": r_reb, "id": "__rebuy__"})

	hud.text("点击武器卡片直接购买 · 左上角关闭返回战场" if is_mob_b else "左键/数字键购枪 · 右键退款 · F3 复购 · F4 智能买枪 · B/Esc 关闭 · F6 换图与准星设置", Vector2(center.x, panel.end.y - 14.0), 12, Color(MILK, 0.88), 1, ui, 0)


static func _draw_map_picker(hud: Control, cs: CSMatchState, center: Vector2, ui: Font, serif: Font, letters: Font) -> void:
	_map_rects.clear()
	var panel := Rect2(center.x - 368.0, center.y - 266.0, 736.0, 532.0)
	hud.draw_rect(panel, Color(INK, 0.96))
	hud.draw_rect(panel, Color(GOLD, 0.86), false, 2.0)
	hud.text("CS 5v5  ·  地图 · 赛制 · 难度 · 竞技设置", Vector2(panel.position.x + 24.0, panel.position.y + 36.0), 22, GOLD, 0, serif, 0)
	var mp_close_r := Rect2(panel.end.x - 42.0, panel.position.y + 10.0, 32.0, 30.0)
	hud.draw_rect(mp_close_r, Color(CRIMSON, 0.22))
	hud.draw_rect(mp_close_r, Color(CRIMSON, 0.72), false, 1.2)
	hud.text("✕", mp_close_r.get_center() + Vector2(0.0, 5.0), 15, MILK, 1, ui, 0)
	_map_rects.append({"rect": mp_close_r, "kind": "close", "id": "__close__"})
	hud.text("局中换图需二次点击确认", Vector2(mp_close_r.position.x - 12.0, panel.position.y + 34.0), 12, Color(MILK, 0.82), 2, ui, 0)
	var mouse := hud.get_local_mouse_position()
	for i in CSClassicMaps.MAPS.size():
		var m: Dictionary = CSClassicMaps.MAPS[i]
		var col_i: int = int(i) % 2
		var row_i: int = int(i) / 2
		var cr := Rect2(panel.position.x + 24.0 + float(col_i) * 352.0, panel.position.y + 56.0 + float(row_i) * 116.0, 336.0, 104.0)
		var mid := String(m.id)
		var is_cur := mid == cs.current_map_id
		var is_pend := cs._pending_map_switch == mid and cs._pending_team_switch < 0
		var hov := cr.has_point(mouse)
		var acc: Color = CRIMSON if is_pend else m.accent
		hud.draw_rect(cr, Color(0.28, 0.08, 0.10, 0.96) if is_pend else (Color(0.11, 0.22, 0.32, 0.96) if hov else (Color(0.08, 0.18, 0.26, 0.94) if is_cur else Color(0.05, 0.11, 0.18, 0.92))))
		hud.draw_rect(Rect2(cr.position.x, cr.position.y, 5.0, cr.size.y), acc)
		hud.draw_rect(cr, GOLD if hov else (acc if (is_cur or is_pend) else Color(MILK, 0.24)), false, 1.8 if (is_cur or hov or is_pend) else 1.1)
		var thumb_r := Rect2(cr.position.x + 12.0, cr.position.y + 12.0, 86.0, 80.0)
		CSHudArt.draw_map_thumb(hud, mid, thumb_r, acc)
		var tx := thumb_r.end.x + 12.0
		hud.text("[%d] %s" % [i + 1, String(m.name_cn)], Vector2(tx, cr.position.y + 30.0), 17, CRIMSON if is_pend else (GOLD if is_cur else MILK), 0, serif, 0)
		var m_code := String(m.get("code", m.id)).to_upper()
		var m_tag := String(m.get("tag", m.short))
		var m_sub := "再次点击确认重置当前战局！" if is_pend else String(m.get("subtitle", m.get("desc", "")))
		hud.text(m_code + "  ·  " + m_tag, Vector2(tx, cr.position.y + 52.0), 11, acc, 0, letters, 0)
		hud.text(m_sub, Vector2(tx, cr.position.y + 78.0), 11, GOLD if is_pend else Color(MILK, 0.88), 0, ui, 0)
		if is_cur and not is_pend:
			hud.text("当前", Vector2(cr.end.x - 10.0, cr.position.y + 24.0), 11, MINT, 2, ui, 0)
		_map_rects.append({"rect": cr, "kind": "map", "id": mid})

	# Row 1: Side Switch (with 2-step confirm mid-match)
	var ty := panel.position.y + 296.0
	var is_ct := cs.rules.player_team == CoreDefusalRules.Team.CT
	var ct_r := Rect2(panel.position.x + 24.0, ty, 336.0, 40.0)
	var t_r := Rect2(panel.position.x + 376.0, ty, 336.0, 40.0)
	for pair in [[ct_r, CoreDefusalRules.Team.CT, "反恐精英 · CT (防守拆包)", CT_BLUE, is_ct], [t_r, CoreDefusalRules.Team.T, "爆破小队 · T (进攻下包)", T_AMBER, not is_ct]]:
		var tr: Rect2 = pair[0]
		var tid: int = int(pair[1])
		var act_t: bool = bool(pair[4])
		var pend_t := cs._pending_team_switch == tid
		var tc: Color = CRIMSON if pend_t else pair[3]
		var thov := tr.has_point(mouse)
		hud.draw_rect(tr, Color(tc, 0.28) if (act_t or pend_t) else (Color(0.10, 0.20, 0.28, 0.94) if thov else Color(0.05, 0.12, 0.18, 0.90)))
		hud.draw_rect(tr, GOLD if thov else (tc if (act_t or pend_t) else Color(MILK, 0.24)), false, 1.5)
		hud.text("再次点击确认切换阵营!" if pend_t else String(pair[2]), tr.get_center() + Vector2(0.0, 5.0), 13, tc if (act_t or pend_t) else MILK, 1, ui, 0)
		_map_rects.append({"rect": tr, "kind": "team", "id": str(tid)})

	# Row 2 & 3: Live Competitive Settings Chips (Bot Diff, Format, Crosshair Mode, Color, Scope Sens, Crouch Toggle!)
	var sy1 := ty + 52.0
	var sy2 := sy1 + 46.0
	var cfg_chips := [
		[Rect2(panel.position.x + 24.0,  sy1, 220.0, 36.0), "diff",   "AI 难度: " + CSMatchMeta.DIFF_LABELS[clampi(cs.bot_difficulty, 0, 3)], MINT],
		[Rect2(panel.position.x + 258.0, sy1, 220.0, 36.0), "fmt",    "赛制: " + CSMatchMeta.FORMAT_LABELS[clampi(cs.match_format, 0, 2)], GOLD],
		[Rect2(panel.position.x + 492.0, sy1, 220.0, 36.0), "crouch", "下蹲: " + ("切换蹲" if cs.crouch_toggle else "按住蹲"), CT_BLUE],
		[Rect2(panel.position.x + 24.0,  sy2, 220.0, 36.0), "ch_mode","准星: " + CSMatchMeta.CROSSHAIR_MODES[clampi(cs.crosshair_mode, 0, 2)], MINT],
		[Rect2(panel.position.x + 258.0, sy2, 220.0, 36.0), "ch_col", "准星配色 (点击切换)", CSMatchMeta.CROSSHAIR_COLORS[clampi(cs.crosshair_color_idx, 0, 4)]],
		[Rect2(panel.position.x + 492.0, sy2, 220.0, 36.0), "sc_sens","开镜灵敏度: %.2fx" % cs.scope_sens_mul, GOLD],
	]
	for ch in cfg_chips:
		var r_c: Rect2 = ch[0]
		var hov_c := r_c.has_point(mouse)
		var cc: Color = ch[3]
		hud.draw_rect(r_c, Color(0.11, 0.22, 0.30, 0.94) if hov_c else Color(0.05, 0.12, 0.18, 0.92))
		hud.draw_rect(r_c, GOLD if hov_c else Color(cc, 0.65), false, 1.2)
		hud.text(String(ch[2]), r_c.get_center() + Vector2(0, 5), 12, cc, 1, ui, 0)
		_map_rects.append({"rect": r_c, "kind": "cfg", "id": String(ch[1])})

	var is_mob_m: bool = cs.game != null and cs.game.is_mobile_ui()
	var net_y := sy2 + 44.0
	var net_node: Node = cs.game.get("cs_net") if cs.game != null else null
	if net_node == null and cs.has_method("get_lan_net"):
		net_node = cs.get_lan_net(false)
	var lan_on: bool = net_node != null and bool(net_node.is_active())
	var disc_room: Dictionary = net_node.first_discovered_room() if (net_node != null and not lan_on and net_node.has_method("first_discovered_room")) else {}
	var lan_r1 := Rect2(panel.position.x + 24.0, net_y, 336.0, 32.0)
	var lan_r2 := Rect2(panel.position.x + 376.0, net_y, 336.0, 32.0)
	var lan_l1 := ("关闭房 · %s" % String(net_node.status_label())) if lan_on else "建立 LAN 5v5 房 (:24895 · Wi-Fi广播)"
	var lan_l2 := ("在线 %d 人 · 断线自动AI补位" % int(net_node.human_count())) if lan_on else (
		("加入发现房 · %s (%s · %d人)" % [String(disc_room.ip), String(CSClassicMaps.meta(String(disc_room.map_id)).short), int(disc_room.humans)]) if not disc_room.is_empty() else "搜索 Wi-Fi 房中… (点此连本机 127.0.0.1)"
	)
	var lan_c2: Color = MINT if not disc_room.is_empty() else (GOLD if not lan_on else CT_BLUE)
	for lp in [[lan_r1, "lan_host", lan_l1, CRIMSON if lan_on else MINT], [lan_r2, "lan_join", lan_l2, lan_c2]]:
		var lr: Rect2 = lp[0]
		var lhov := lr.has_point(mouse)
		var lc: Color = lp[3]
		hud.draw_rect(lr, Color(0.11, 0.22, 0.30, 0.94) if lhov else Color(0.05, 0.12, 0.18, 0.92))
		hud.draw_rect(lr, GOLD if lhov else Color(lc, 0.65), false, 1.2)
		hud.text(String(lp[2]), lr.get_center() + Vector2(0, 4), 11, lc, 1, ui, 0)
		_map_rects.append({"rect": lr, "kind": "cfg", "id": String(lp[1])})

	hud.text("点右上角 ✕ 关闭面板  ·  准星/灵敏度/下蹲设置自动保存" if is_mob_m else "F6 / Esc 关闭面板  ·  准星/灵敏度/下蹲设置自动保存", Vector2(center.x, panel.end.y - 10.0), 11, Color(MILK, 0.82), 1, ui, 0)


static func handle_map_picker_click(cs: CSMatchState, click_pos: Vector2) -> void:
	for entry in _map_rects:
		if (entry.rect as Rect2).has_point(click_pos):
			var kind := String(entry.kind)
			if kind == "close":
				cs._set_map_picker(false)
			elif kind == "map":
				cs.request_map_switch(String(entry.id))
			elif kind == "team":
				cs.request_map_switch(cs.current_map_id, int(entry.id))
			elif kind == "cfg":
				match String(entry.id):
					"diff": cs.bot_difficulty = (cs.bot_difficulty + 1) % 4
					"fmt":
						cs.match_format = (cs.match_format + 1) % 3
						CSMatchMeta.save_cs_prefs(cs)
						cs.switch_map(cs.current_map_id)
						return
					"crouch": cs.crouch_toggle = not cs.crouch_toggle; cs._crouch_toggled = false
					"ch_mode": cs.crosshair_mode = (cs.crosshair_mode + 1) % 3
					"ch_col": cs.crosshair_color_idx = (cs.crosshair_color_idx + 1) % CSMatchMeta.CROSSHAIR_COLORS.size()
					"sc_sens": cs.scope_sens_mul = 0.65 if cs.scope_sens_mul >= 1.30 else snappedf(cs.scope_sens_mul + 0.15, 0.05)
					"lan_host":
						if cs.has_method("toggle_lan_host"): cs.toggle_lan_host()
					"lan_join":
						if cs.has_method("join_lan_local"): cs.join_lan_local()
				CSMatchMeta.save_cs_prefs(cs)
				if cs.game and cs.game.sound: cs.game.sound.play("click", -12.0, 1.18)
				cs.mark_hud_dirty()
			return


static func _draw_scoreboard_modal(hud: Control, cs: CSMatchState, center: Vector2, ui: Font, serif: Font, letters: Font) -> void:
	_over_rects.clear()
	var rules := cs.rules
	var is_over := rules.phase == CoreDefusalRules.Phase.MATCH_OVER
	var panel := Rect2(center.x - 384.0, center.y - 278.0, 768.0, 556.0 if is_over else 516.0)
	hud.draw_rect(panel, Color(INK, 0.95))
	hud.draw_rect(panel, Color(GOLD if is_over else CT_BLUE, 0.85), false, 2.0)
	var m_title := String(cs.map_data.get("name_cn", "CS 5v5"))
	var won := rules.match_winner == rules.player_team
	var header := ("%s · 胜利夺冠!" if won else "%s · 战败总结") % m_title if is_over else "%s · 实时战绩面板 (5v5)" % m_title
	hud.text(header, Vector2(panel.position.x + 24.0, panel.position.y + 36.0), 23, GOLD if (is_over and won) else (CRIMSON if is_over else MILK), 0, serif, 0)
	hud.text("CT %d  :  %d T   ·   第 %d 回合" % [rules.ct_score, rules.t_score, rules.round_num], Vector2(panel.end.x - 24.0, panel.position.y + 36.0), 19, MILK, 2, letters, 0)

	var ct_rows: Array[Dictionary] = []
	var t_rows: Array[Dictionary] = []
	var sb_util := {"he": "高爆手雷", "flash": "闪光弹", "smoke": "烟雾弹", "molo": "燃烧弹", "c4": "C4炸弹"}
	var p_gear := ("甲" if float(cs.player_wallet.get("armor", 0.0)) > 0.0 else "") + ("盔" if bool(cs.player_wallet.get("helmet", false)) else "") + ("拆" if bool(cs.player_wallet.get("defuse_kit", false)) else "")
	var p_row := {
		"name": "你 (行者)", "alive": cs.player_alive, "kills": cs.player_kills, "deaths": cs.player_deaths, "mvps": cs.player_mvps,
		"money": int(cs.player_wallet.get("money", 0)), "weapon": String(sb_util.get(cs.active_weapon_id, cs.weapon_cfg(cs.active_weapon_id).get("name", cs.active_weapon_id))),
		"gear": p_gear, "c4": cs.player_has_c4, "is_player": true, "same_team": true,
	}
	if rules.player_team == CoreDefusalRules.Team.CT: ct_rows.append(p_row)
	else: t_rows.append(p_row)
	for b in cs.bots:
		var same_t := int(b.team) == rules.player_team
		var bg := ("甲" if float(b.wallet.get("armor", 0.0)) > 0.0 else "") + ("盔" if bool(b.wallet.get("helmet", false)) else "") + ("拆" if bool(b.wallet.get("defuse_kit", false)) else "")
		var row := {
			"name": String(b.name), "alive": bool(b.alive), "kills": int(b.kills), "deaths": int(b.deaths), "mvps": int(b.get("mvps", 0)),
			"money": int(b.wallet.get("money", 0)), "weapon": String(cs.weapon_cfg(String(b.weapon_id)).get("name", String(b.weapon_id))),
			"gear": bg, "c4": bool(b.has_c4), "is_player": false, "same_team": same_t,
		}
		if int(b.team) == CoreDefusalRules.Team.CT: ct_rows.append(row)
		else: t_rows.append(row)

	var y := panel.position.y + 56.0
	var ct_lb := CoreTacticalEconomy.loss_bonus_for_streak(maxi(1, rules.ct_loss_streak + 1))
	var t_lb := CoreTacticalEconomy.loss_bonus_for_streak(maxi(1, rules.t_loss_streak + 1))
	for block in [["反恐精英 · CT  (下局连败补贴 $%d)" % ct_lb, CT_BLUE, ct_rows], ["爆破小队 · T  (下局连败补贴 $%d)" % t_lb, T_AMBER, t_rows]]:
		hud.draw_rect(Rect2(panel.position.x + 20.0, y, panel.size.x - 40.0, 24.0), Color(block[1], 0.20))
		hud.text(String(block[0]), Vector2(panel.position.x + 32.0, y + 17.0), 13, block[1], 0, ui, 0)
		hud.text("主战装备 / 护甲", Vector2(panel.position.x + 286.0, y + 17.0), 13, Color(MILK, 0.78), 0, ui, 0)
		hud.text("资金", Vector2(panel.position.x + 510.0, y + 17.0), 13, Color(MILK, 0.78), 0, ui, 0)
		hud.text("MVP", Vector2(panel.position.x + 592.0, y + 17.0), 13, GOLD, 0, letters, 0)
		hud.text("K / D", Vector2(panel.end.x - 32.0, y + 17.0), 13, Color(MILK, 0.78), 2, letters, 0)
		y += 28.0
		var ri := 0
		for r in block[2]:
			var rr := Rect2(panel.position.x + 20.0, y, panel.size.x - 40.0, 30.0)
			var is_me := bool(r.is_player)
			var reveal := is_over or bool(r.same_team)
			var row_bg := Color(0.12, 0.26, 0.36, 0.92) if is_me else (Color(0.06, 0.13, 0.20, 0.84) if ri % 2 == 0 else Color(0.04, 0.10, 0.16, 0.78))
			hud.draw_rect(rr, row_bg)
			if is_me: hud.draw_rect(rr, Color(GOLD, 0.78), false, 1.4)
			hud.draw_circle(Vector2(rr.position.x + 14.0, y + 15.0), 4.0, block[1] if bool(r.alive) else Color(MILK, 0.24))
			var col_n := GOLD if is_me else (MILK if bool(r.alive) else Color(MILK, 0.44))
			# Strict competitive fog-of-war: NEVER leak enemy C4 carrier, weapon, or $money during live rounds!
			var tag := (" [C4]" if (bool(r.c4) and reveal) else "") + ("" if bool(r.alive) else " (阵亡)")
			hud.text(String(r.name) + tag, Vector2(rr.position.x + 26.0, y + 20.0), 13, col_n, 0, ui, 0)
			var w_disp := (String(r.weapon) + (" [%s]" % String(r.gear) if not String(r.gear).is_empty() else "")) if reveal else "— 保密 —"
			hud.text(w_disp, Vector2(panel.position.x + 286.0, y + 20.0), 12, Color(MILK, 0.88 if (bool(r.alive) and reveal) else 0.42), 0, ui, 0)
			hud.text(("$%d" % int(r.money)) if reveal else "—", Vector2(panel.position.x + 510.0, y + 20.0), 13, GOLD if reveal else Color(MILK, 0.35), 0, letters, 0)
			var mv_n := int(r.mvps)
			hud.text(("★%d" % mv_n) if mv_n > 0 else "·", Vector2(panel.position.x + 592.0, y + 20.0), 13, GOLD if mv_n > 0 else Color(MILK, 0.30), 0, ui, 0)
			hud.text("%d / %d" % [int(r.kills), int(r.deaths)], Vector2(panel.end.x - 32.0, y + 20.0), 14, MINT if int(r.kills) > 0 else MILK, 2, letters, 0)
			y += 31.0
			ri += 1
		y += 8.0

	if is_over:
		var hs_pct := roundi(100.0 * float(cs.player_hs_kills) / float(maxi(1, cs.player_kills)))
		var adr := roundi(cs.player_damage_dealt / float(maxi(1, rules.round_num)))
		var elo_now := int(cs.game.progress.cs_elo) if (cs.game and cs.game.progress) else 1000
		var rk := CSMatchMeta.rank_for_elo(elo_now)
		var elo_s := "%s%d ELO (%s %d)" % ["+" if cs._match_elo_delta >= 0 else "", cs._match_elo_delta, String(rk.name), elo_now]
		var stat_s := "爆头率 %d%% · ADR %d · MVP ★%d · +%d币 · %s" % [hs_pct, adr, cs.player_mvps, cs._match_credits_earned, elo_s]
		hud.text(stat_s, Vector2(center.x, panel.end.y - 68.0), 13, MINT, 1, ui, 0)
		var mouse := hud.get_local_mouse_position()
		var r_again := Rect2(center.x - 246.0, panel.end.y - 52.0, 232.0, 38.0)
		var r_exit := Rect2(center.x + 14.0, panel.end.y - 52.0, 232.0, 38.0)
		var is_mob_s: bool = cs.game != null and cs.game.is_mobile_ui()
		var is_standalone_cs: bool = cs.game != null and cs.game.has_method("on_cs_standalone_leave")
		var exit_lbl := ("退出独立端" if is_standalone_cs else ("返回主菜单" if cs._launched_from_title else "返回自由探索")) if is_mob_s else ("退出独立客户端 [Esc]" if is_standalone_cs else ("返回主菜单 [Esc]" if cs._launched_from_title else "返回自由探索 [Esc]"))
		var again_lbl := "再来一局" if is_mob_s else "再来一局 [Enter]"
		for b_spec in [[r_again, "rematch", again_lbl, GOLD], [r_exit, "leave", exit_lbl, CT_BLUE]]:
			var br2: Rect2 = b_spec[0]
			var hov := br2.has_point(mouse)
			hud.draw_rect(br2, Color(b_spec[3], 0.28) if hov else Color(0.06, 0.14, 0.22, 0.94))
			hud.draw_rect(br2, b_spec[3], false, 1.6)
			hud.text(String(b_spec[2]), br2.get_center() + Vector2(0, 5), 14, MILK if hov else b_spec[3], 1, ui, 0)
			_over_rects.append({"rect": br2, "action": String(b_spec[1])})
	else:
		var is_mob_sb: bool = cs.game != null and cs.game.is_mobile_ui()
		hud.text("点左上角关闭战绩面板   ·   敌方经济/武器已按竞技迷雾隐藏" if is_mob_sb else "松开 Tab 关闭战绩面板   ·   敌方经济/武器已按竞技迷雾隐藏   ·   Esc 暂停", Vector2(center.x, panel.end.y - 16.0), 13, Color(MILK, 0.84), 1, ui, 0)


static func handle_match_over_click(cs: CSMatchState, click_pos: Vector2) -> void:
	for entry in _over_rects:
		if (entry.rect as Rect2).has_point(click_pos):
			if String(entry.action) == "rematch":
				cs.start(cs.game, cs.rules.player_team, -1, cs.current_map_id)
			elif String(entry.action) == "leave":
				cs.leave()
			return


static func handle_buy_click(cs: CSMatchState, click_pos: Vector2, _hud_size: Vector2) -> void:
	for entry in _buy_rects:
		if (entry.rect as Rect2).has_point(click_pos):
			var id := String(entry.id)
			if id == "__close__":
				cs._set_buy_menu(false)
			elif id == "__refund__":
				cs.refund_last_purchase()
			elif id == "__rebuy__":
				cs.rebuy_previous()
			elif id == "__quick__":
				cs.quick_buy_full()
			else:
				cs.buy(id)
			return
