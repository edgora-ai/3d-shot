class_name RoyaleInventoryHUD
extends RefCounted
## Layer 3 Battle Royale V3 PUBG Tactical HUD:
## - ADS Optical Scopes (Red-Dot 1.5x, 4x ACOG, Airtight 16:9 8x Mil-Dot Sniper) + Flashbang Whiteout
## - Bottom-Left PUBG Loadout, Real Ammo/Reload, 5-Bomb Strip, Lv1-3 Gear Badges, Boost & Posture Pill
## - Interactive B/I Tactical Backpack & Attachments Overlay (clickable Optics/Muzzle/ExtMag/Meds/Bombs)
## Called STRICTLY inside `if in_br:` -> 0.000% pixel impact on Golden Baselines #01-#20!

const BOMB_LABELS := {"frag": "破片", "smoke": "烟雾", "flash": "闪光", "molotov": "燃烧", "c4": "C4"}
const BOMB_COLS := {"frag": "ff9442", "smoke": "78f2ff", "flash": "fff2a8", "molotov": "ff5e28", "c4": "ff4442"}
const OPTIC_NAMES := {"none": "机瞄", "reddot": "红点", "x4": "4×镜", "x8": "8×镜"}
const MUZZLE_NAMES := {"none": "无枪口", "comp": "补偿器", "suppressor": "消音器"}
const HEAL_NAMES := {"bandage": "绷带包扎", "first_aid": "急救包", "medkit": "全能医疗箱", "energy_drink": "能量饮料"}


static func draw_optics_and_fx(h) -> void:
	var game = h.game
	if not (game.royale and game.royale.active):
		return
	var br = game.royale
	# 1. ADS Optical Scopes (only when main gameplay camera is active; never stamps over external side QA views!)
	if game.aim and not br.dropping and not game.driving and not br.inventory_open and game.camera and game.camera.current:
		var opt: String = br.active_optic()
		if opt == "x8":
			_draw_8x_scope(h)
		elif opt == "x4":
			_draw_4x_acog(h)
		elif opt == "reddot":
			_draw_reddot(h)
	# 2. Flashbang Whiteout Overlay
	if float(br.flash_blind) > 0.02:
		var fb := clampf(float(br.flash_blind) / 1.8, 0.0, 0.94)
		h.draw_rect(Rect2(Vector2.ZERO, h.size), Color(0.98, 0.99, 1.0, fb))


static func _optical_range_m(h) -> int:
	var game = h.game
	if game == null or game.camera == null or game.world == null:
		return 100
	var ro: Vector3 = game.camera.global_position
	var rd: Vector3 = -game.camera.global_basis.z
	var d := 6.0
	for _i in 26:
		var pt := ro + rd * d
		var gy: float = maxf(float(game.world.height(Vector2(pt.x, pt.z))), 3.5)
		if pt.y <= gy:
			return clampi(roundi(d), 5, 420)
		d += 4.0 if d < 60.0 else (12.0 if d < 180.0 else 24.0)
	return 400


static func _draw_8x_scope(h) -> void:
	var c: Vector2 = h.center
	var rad: float = minf(h.size.x, h.size.y) * 0.44
	var w: float = h.size.x
	var hh: float = h.size.y
	var black := Color(0.015, 0.02, 0.028, 1.0)
	# Airtight 16:9 4-quadrant outer mask + 128-seg ring annulus (ZERO edge light leaks!)
	var segs := 32
	for q in 4:
		var a0 := float(q) * PI * 0.5
		var corner := Vector2(w if q in [0, 3] else 0.0, hh if q in [0, 1] else 0.0)
		var pts := PackedVector2Array()
		pts.append(corner)
		if q == 0: pts.append(Vector2(w, c.y))
		elif q == 1: pts.append(Vector2(c.x, hh))
		elif q == 2: pts.append(Vector2(0.0, c.y))
		else: pts.append(Vector2(c.x, 0.0))
		for s in range(segs + 1):
			var a := a0 + float(s) / float(segs) * PI * 0.5
			pts.append(c + Vector2(cos(a), sin(a)) * rad)
		if q == 0: pts.append(Vector2(c.x, hh))
		elif q == 1: pts.append(Vector2(0.0, c.y))
		elif q == 2: pts.append(Vector2(c.x, 0.0))
		else: pts.append(Vector2(w, c.y))
		h.draw_colored_polygon(pts, black)
	# Crisp black stadia lines + illuminated Mil-Dot ticks
	h.draw_arc(c, rad, 0.0, TAU, 96, Color(0.06, 0.08, 0.11, 0.98), 6.0, true)
	h.draw_arc(c, rad - 3.0, 0.0, TAU, 96, Color(0.35, 0.85, 0.98, 0.25), 1.5, true)
	h.draw_line(Vector2(c.x - rad, c.y), Vector2(c.x + rad, c.y), Color(0.04, 0.05, 0.06, 0.92), 1.5)
	h.draw_line(Vector2(c.x, c.y - rad), Vector2(c.x, c.y + rad), Color(0.04, 0.05, 0.06, 0.92), 1.5)
	# Heavy outer posts
	h.draw_line(Vector2(c.x - rad, c.y), Vector2(c.x - rad * 0.52, c.y), black, 5.2)
	h.draw_line(Vector2(c.x + rad * 0.52, c.y), Vector2(c.x + rad, c.y), black, 5.2)
	h.draw_line(Vector2(c.x, c.y + rad * 0.52), Vector2(c.x, c.y + rad), black, 5.2)
	for mi in range(-4, 5):
		if mi == 0: continue
		var d := float(mi) * 28.0
		h.draw_circle(Vector2(c.x + d, c.y), 2.2, Color(0.04, 0.05, 0.06, 0.95))
		h.draw_circle(Vector2(c.x, c.y + d), 2.2, Color(0.04, 0.05, 0.06, 0.95))
	h.draw_circle(c, 2.4, Color("ff3b32"))
	var rng_m := _optical_range_m(h)
	h.text("8× MIL-DOT   ·   RANGE %03dM" % rng_m, Vector2(c.x, c.y + rad - 26.0), 12, Color("84f4ff", 0.90), 1, h.letters, 1)


static func _draw_4x_acog(h) -> void:
	var c: Vector2 = h.center
	var rad: float = minf(h.size.x, h.size.y) * 0.34
	# Crisp tactical optical vignette + anodized dual-rim ACOG housing + upper lens glare arc
	var outer_r: float = h.size.length() * 0.52
	var ring_w := maxf(1.0, outer_r - rad)
	h.draw_arc(c, rad + ring_w * 0.5, 0.0, TAU, 72, Color(0.015, 0.024, 0.035, 0.80), ring_w, true)
	h.draw_arc(c, rad + 2.0, 0.0, TAU, 84, Color(0.03, 0.045, 0.06, 0.98), 14.0, true)
	h.draw_arc(c, rad - 5.0, 0.0, TAU, 84, Color("ffbe48", 0.34), 1.6, true)
	h.draw_arc(c, rad - 9.0, -PI * 0.78, -PI * 0.22, 24, Color(0.75, 0.92, 1.0, 0.14), 2.2, true)
	# Illuminated crimson-gold chevron tip + horizontal windage + BDC vertical range drop ticks
	var chev := Color("ff4c32")
	h.stroke(c + Vector2(-10.0, 10.0), c, chev, 2.5)
	h.stroke(c, c + Vector2(10.0, 10.0), chev, 2.5)
	h.draw_line(c + Vector2(-rad * 0.76, 0.0), c + Vector2(-24.0, 0.0), Color(0.05, 0.06, 0.08, 0.84), 1.6)
	h.draw_line(c + Vector2(24.0, 0.0), c + Vector2(rad * 0.76, 0.0), Color(0.05, 0.06, 0.08, 0.84), 1.6)
	h.draw_line(c + Vector2(0.0, 16.0), c + Vector2(0.0, rad * 0.72), Color(0.05, 0.06, 0.08, 0.90), 1.8)
	for bi in range(1, 5):
		var by := c.y + 18.0 + float(bi) * 26.0
		var bw := maxf(6.0, 26.0 - float(bi) * 4.0)
		h.draw_line(Vector2(c.x - bw, by), Vector2(c.x + bw, by), Color(0.05, 0.06, 0.08, 0.92), 1.6)
	var rng_m := _optical_range_m(h)
	h.text("4× ACOG   ·   %03dM" % rng_m, Vector2(c.x, c.y + rad - 22.0), 12, Color("ffcf68", 0.92), 1, h.letters, 1)


static func _draw_reddot(h) -> void:
	# Sleek minimalist holographic reflex reticle (NO clunky black rectangular frame floating over viewport!)
	var c: Vector2 = h.center
	h.draw_arc(c, 19.0, 0.0, TAU, 40, Color(0.05, 0.08, 0.11, 0.55), 3.0, true)
	h.draw_arc(c, 19.0, 0.0, TAU, 40, Color("ff5c48", 0.72), 1.3, true)
	for i in 4:
		var d := Vector2.from_angle(float(i) * PI * 0.5)
		h.stroke(c + d * 14.0, c + d * 23.0, Color("ff5c48", 0.85), 1.5)
	h.draw_circle(c, 4.2, Color("ff3b32", 0.32))
	h.draw_circle(c, 2.2, Color("ff4438"))


static func loadout_pod_rect(vp_size: Vector2, is_mobile: bool) -> Rect2:
	if not is_mobile:
		return Rect2(26.0, vp_size.y - 176.0, 446.0, 152.0)
	var s := clampf(minf(vp_size.x / 1280.0, vp_size.y / 720.0), 0.72, 1.35)
	var left_edge := 228.0 * s
	var right_edge := vp_size.x - roundf(22.0 * s) - 386.0 * s
	var avail_w := maxf(296.0, right_edge - left_edge)
	var pod_w := clampf(avail_w - 16.0, 296.0, 446.0)
	var pod_x := clampf(vp_size.x * 0.5 - pod_w * 0.5, left_edge, maxf(left_edge, right_edge - pod_w))
	# Always clear mobile bottom w_next/prone strip (y = h - my - 42*s) with >=12px air gap at 720p/810p/20:9/4:3!
	var pod_y := vp_size.y - maxf(222.0, 208.0 * s + 16.0)
	return Rect2(pod_x, pod_y, pod_w, 152.0)


static func draw_br_loadout_hud(h) -> void:
	var game = h.game
	var br = game.royale
	var inv: CoreBRInventory = br.inv
	var catalog: Dictionary = br.br_catalog

	# 1. Bottom-Left (Desktop) / Bottom-Center (Mobile clear of left joystick & bottom pills!) PUBG Tactical Loadout Card
	var mob_br0: bool = game.is_mobile_ui()
	# Keep 4x/8x optical lens 100% unobstructed on mobile while ADS-scoped!
	if mob_br0 and game.aim and not br.dropping and br.active_optic() in ["x4", "x8"]:
		return
	var pod := loadout_pod_rect(h.size, mob_br0)
	h.chamfer_panel(pod, Color("05121ee2"), Color(h.MINT, 0.48), h.GOLD, false, 8.0)

	# Row 1: Active Weapon Name + Attachments + Giant MAG / RESERVE Counter
	var entry := inv.active_weapon_entry()
	var wid := inv.active_weapon_id()
	var cfg := inv.active_weapon_cfg(catalog)
	var w_name := String(cfg.get("name", wid))
	if inv.active_slot == 5:
		w_name = String(catalog.get("throwables", {}).get(inv.active_bomb, {}).get("name", inv.active_bomb))
	h.text(w_name, pod.position + Vector2(16.0, 26.0), 18, h.WHITE, 0, h.serif, 1)

	if inv.active_slot in [1, 2, 3]:
		var mag_n := int(entry.get("mag", 0))
		var res_n := inv.ammo_reserve_for(entry, catalog)
		var mag_cap := inv.mag_capacity(entry, catalog)
		var mag_col: Color = Color("ff584c") if mag_n <= maxi(1, mag_cap / 5) else h.GOLD
		var ammo_s := "装弹中..." if float(br.reload_t) > 0.0 else ("%02d / %03d" % [mag_n, res_n])
		h.text(ammo_s, Vector2(pod.end.x - 16.0, pod.position.y + 28.0), 21, h.MINT if float(br.reload_t) > 0.0 else mag_col, 2, h.letters, 1)
		# Attachment badges right under weapon title
		var ax := pod.position.x + 16.0
		var ay := pod.position.y + 34.0
		var opt_lbl: String = String(OPTIC_NAMES.get(String(entry.get("optic", "none")), "机瞄"))
		var muz_lbl: String = String(MUZZLE_NAMES.get(String(entry.get("muzzle", "none")), "无枪口"))
		var tags := [[opt_lbl, "84f8ff"], [muz_lbl, "ffdc78"]]
		if bool(entry.get("ext_mag", false)):
			tags.append(["扩容匣", "6effbe"])
		for tg in tags:
			var tw: float = h.ui.get_string_size(String(tg[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 14.0
			var tr := Rect2(ax, ay, tw, 18.0)
			h.draw_rect(tr, Color("0a1f30d8"))
			h.draw_rect(tr, Color(String(tg[1]), 0.62), false, 1.0)
			h.text(String(tg[0]), Vector2(tr.get_center().x, ay + 13.0), 11, Color(String(tg[1])), 1, h.ui, 0)
			ax += tw + 6.0
	elif inv.active_slot == 5:
		var bc := int(inv.bombs.get(inv.active_bomb, 0))
		h.text("×%d" % bc, Vector2(pod.end.x - 16.0, pod.position.y + 28.0), 22, Color(String(BOMB_COLS.get(inv.active_bomb, "ffdc78"))), 2, h.letters, 1)
		h.text("按住右侧「投掷」预瞄/捏雷 · 松手投掷" if mob_br0 else "按住 G 抛物线预瞄/捏雷 · 松手投掷", pod.position + Vector2(16.0, 48.0), 11, Color(h.MILK, 0.85), 0, h.ui, 0)
	else:
		h.text("MELEE", Vector2(pod.end.x - 16.0, pod.position.y + 28.0), 18, h.MINT, 2, h.letters, 1)

	# Row 2: 5 Loadout Slot Chips [1] Primary1  [2] Primary2  [3] Sidearm  [4] Knife  [5] Bomb
	var slot_titles := [
		_short_wname(inv.primary_1, catalog, "空主武1"),
		_short_wname(inv.primary_2, catalog, "空主武2"),
		_short_wname(inv.sidearm, catalog, "手枪"),
		"短刃",
		String(BOMB_LABELS.get(inv.active_bomb, "投掷")),
	]
	var sx := pod.position.x + 14.0
	var sy := pod.position.y + 60.0
	var sw := (pod.size.x - 28.0 - 20.0) / 5.0
	for si in 5:
		var is_cur := (inv.active_slot == si + 1)
		var sr := Rect2(sx + float(si) * (sw + 5.0), sy, sw, 26.0)
		h.draw_rect(sr, Color("142c3ee8") if is_cur else Color("081622b8"))
		h.draw_rect(sr, h.GOLD if is_cur else Color(h.MILK, 0.24), false, 1.5 if is_cur else 1.0)
		h.text("%d %s" % [si + 1, slot_titles[si]], Vector2(sr.get_center().x, sy + 18.0), 11, h.GOLD if is_cur else Color(h.MILK, 0.84), 1, h.ui, 0)

	# Row 3: 5 Tactical Bombs Strip (HE / Smoke / Flash / Molotov / C4)
	var by := pod.position.y + 92.0
	for bi in CoreBRInventory.BOMB_ORDER.size():
		var bk: String = CoreBRInventory.BOMB_ORDER[bi]
		var cnt := int(inv.bombs.get(bk, 0))
		var is_b := (inv.active_bomb == bk)
		var bcol := Color(String(BOMB_COLS.get(bk, "ffdc78")))
		var br_r := Rect2(sx + float(bi) * (sw + 5.0), by, sw, 24.0)
		h.draw_rect(br_r, Color("182838e2") if is_b else Color("06131ec4"))
		h.draw_rect(br_r, bcol if is_b else Color(bcol, 0.35 if cnt > 0 else 0.14), false, 1.3 if is_b else 1.0)
		h.text("%s ×%d" % [String(BOMB_LABELS[bk]), cnt], Vector2(br_r.get_center().x, by + 16.0), 11, bcol if cnt > 0 else Color("607080"), 1, h.ui, 0)

	# Row 4: Lv1-3 Helmet / Vest / Backpack + Energy Boost + Controls Hint
	var gy := pod.position.y + 122.0
	var gear_items := [
		["头Lv%d" % inv.helmet_tier, inv.helmet_tier, inv.helmet_hp / maxf(1.0, CoreBRInventory.HELMET_MAX[maxi(1, inv.helmet_tier)])],
		["甲Lv%d" % inv.vest_tier, inv.vest_tier, inv.vest_hp / maxf(1.0, CoreBRInventory.VEST_MAX[maxi(1, inv.vest_tier)])],
		["包Lv%d" % inv.backpack_tier, inv.backpack_tier, 1.0 if inv.backpack_tier > 0 else 0.0],
	]
	var gx := pod.position.x + 14.0
	var pod_scale := pod.size.x / 446.0
	var gw := roundf(72.0 * pod_scale)
	var gstep := roundf(77.0 * pod_scale)
	for gi in gear_items:
		var t_lv := int(gi[1])
		var gcol: Color = Color("607080") if t_lv <= 0 else (Color("6cf8ff") if t_lv == 1 else (Color("d896ff") if t_lv == 2 else Color("ffcf48")))
		var gr := Rect2(gx, gy, gw, 22.0)
		h.draw_rect(gr, Color("06131ed4"))
		if t_lv > 0:
			h.draw_rect(Rect2(gr.position.x, gr.end.y - 3.0, gr.size.x * clampf(float(gi[2]), 0.0, 1.0), 3.0), gcol)
		h.draw_rect(gr, Color(gcol, 0.65), false, 1.0)
		h.text(String(gi[0]), Vector2(gr.get_center().x, gy + 15.0), 11, gcol, 1, h.ui, 0)
		gx += gstep
	# Energy Boost Mini Meter + B Backpack shortcut badge
	var rem_w := maxf(110.0, pod.end.x - 14.0 - gx)
	var bst_w := roundf(rem_w * 0.52)
	var bst_r := Rect2(gx, gy, bst_w, 22.0)
	h.draw_rect(bst_r, Color("06131ed4"))
	if inv.boost > 0.5:
		h.draw_rect(Rect2(bst_r.position.x, bst_r.end.y - 4.0, bst_r.size.x * clampf(inv.boost / 100.0, 0.0, 1.0), 4.0), Color("ffaa38"))
	h.draw_rect(bst_r, Color("ffaa38", 0.62 if inv.boost > 0.5 else 0.25), false, 1.0)
	h.text("能量 %d%%" % roundi(inv.boost), Vector2(bst_r.get_center().x, gy + 15.0), 11, Color("ffd278"), 1, h.ui, 0)
	var mob_br: bool = game.is_mobile_ui()
	var bag_r := Rect2(bst_r.end.x + 5.0, gy, maxf(54.0, pod.end.x - 14.0 - (bst_r.end.x + 5.0)), 22.0)
	h.draw_rect(bag_r, Color("0b2234e0"))
	h.draw_rect(bag_r, Color(h.MINT, 0.72), false, 1.0)
	h.text("背包" if (mob_br and bag_r.size.x < 76.0) else ("背包 / 配件" if mob_br else "B 背包/配件"), Vector2(bag_r.get_center().x, gy + 15.0), 11, h.MINT, 1, h.ui, 0)

	# 2. Posture + Q/E Lean Status Pill & Planted C4 Detonate Alert right above Loadout Pod
	var post_txt := ("匍匐隐匿" if game.prone else ("蹲伏潜行" if game.crouching else "站立态势")) if mob_br else ("匍匐隐匿 [Z]" if game.prone else ("蹲伏潜行 [Ctrl]" if game.crouching else "站立态势 [Z趴/Q·E探]"))
	if int(game.lean_dir) < 0: post_txt = ("< 左侧探头 · " if mob_br else "◀ 左侧探头 [Q]  ·  ") + ("蹲伏" if game.crouching else "站立")
	elif int(game.lean_dir) > 0: post_txt = ("右侧探头 > · " if mob_br else "右侧探头 [E] ▶  ·  ") + ("蹲伏" if game.crouching else "站立")
	var pw: float = h.ui.get_string_size(post_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 22.0
	var pr := Rect2(pod.position.x, pod.position.y - 30.0, pw, 24.0)
	var pcol: Color = Color("6effbe") if game.prone else (Color("ffcf48") if int(game.lean_dir) != 0 else Color("84e8ff"))
	h.draw_rect(pr, Color("061420cc"))
	h.draw_rect(pr, Color(pcol, 0.72), false, 1.1)
	h.text(post_txt, Vector2(pr.get_center().x, pr.position.y + 16.0), 12, pcol, 1, h.ui, 0)

	if not br.planted_c4s.is_empty():
		var pulse := 0.65 + 0.35 * sin(h.animation * 12.0)
		var c4_txt := ("● C4 已贴附 ×%d · 点击右侧「引爆」!" if mob_br else "● C4 已贴附 ×%d  ·  Shift+G 遥控引爆!") % br.planted_c4s.size()
		var c4_w: float = h.ui.get_string_size(c4_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 24.0
		var c4_r := Rect2(pr.end.x + 8.0, pod.position.y - 30.0, c4_w, 24.0)
		h.draw_rect(c4_r, Color(0.32, 0.05, 0.06, 0.90))
		h.draw_rect(c4_r, Color(1.0, 0.30, 0.25, pulse), false, 1.5)
		h.text(c4_txt, Vector2(c4_r.get_center().x, c4_r.position.y + 16.0), 12, Color("ff8c84"), 1, h.ui, 1)

	# 3. Center Progress Arcs (Heal Cast / Grenade Cook Fuse / Reload Bar)
	if float(br.heal_cast) > 0.0:
		var pct := clampf(1.0 - float(br.heal_cast) / maxf(0.1, float(br.heal_total)), 0.0, 1.0)
		var cc: Vector2 = h.center + Vector2(0.0, 78.0)
		h.draw_circle(cc, 34.0, Color(0.03, 0.09, 0.14, 0.84))
		h.draw_arc(cc, 30.0, 0.0, TAU, 48, Color(1.0, 1.0, 1.0, 0.16), 4.0, true)
		h.draw_arc(cc, 30.0, -PI * 0.5, -PI * 0.5 + TAU * pct, 48, Color("68ffce"), 4.6, true)
		h.text("%.1fs" % float(br.heal_cast), cc + Vector2(0.0, 6.0), 15, h.WHITE, 1, h.letters, 1)
		var hnm: String = String(HEAL_NAMES.get(String(br.active_heal_kind), "战术医疗"))
		h.text("正在使用 %s..." % hnm, cc + Vector2(0.0, 52.0), 14, Color("84ffeb"), 1, h.ui, 1)
	elif bool(br.cook_active) and float(br.cook_max) > 0.0:
		var frac := clampf(float(br.cook_t) / float(br.cook_max), 0.0, 1.0)
		var cc: Vector2 = h.center + Vector2(0.0, -56.0)
		var fcol := Color("ff3b32") if frac < 0.35 else Color("ffcf48")
		h.draw_circle(cc, 25.0, Color(0.04, 0.09, 0.14, 0.88))
		h.draw_arc(cc, 21.0, -PI * 0.5, -PI * 0.5 + TAU * frac, 40, fcol, 4.2, true)
		h.text("%.1f" % float(br.cook_t), cc + Vector2(0.0, 5.0), 14, fcol, 1, h.letters, 1)
		var lbl := "捏雷引信 · 松开「投掷」瞬爆出手" if mob_br else "捏雷引信 · 松开 G 瞬爆出手"
		var lw: float = h.ui.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 22.0
		var lbox := Rect2(cc.x - lw * 0.5, cc.y - 54.0, lw, 24.0)
		h.draw_rect(lbox, Color("05121ee6"))
		h.draw_rect(lbox, Color(fcol, 0.78), false, 1.2)
		h.text(lbl, Vector2(cc.x, lbox.position.y + 16.0), 12, fcol, 1, h.ui, 1)
	elif float(br.reload_t) > 0.0:
		var pct := clampf(1.0 - float(br.reload_t) / maxf(0.1, float(br.reload_total)), 0.0, 1.0)
		h.draw_arc(h.center, 22.0, 0.0, TAU, 32, Color(0.03, 0.08, 0.13, 0.78), 4.5, true)
		h.draw_arc(h.center, 22.0, -PI * 0.5, -PI * 0.5 + TAU * pct, 32, h.MINT, 2.8, true)
		h.text("换弹 %.1fs" % float(br.reload_t), h.center + Vector2(0.0, 38.0), 12, h.MINT, 1, h.ui, 1)


static func _short_wname(entry: Dictionary, catalog: Dictionary, fallback: String) -> String:
	if entry.is_empty():
		return fallback
	var wid := String(entry.get("id", ""))
	match wid:
		"ak47": return "AKM-47"
		"m4a1": return "M416"
		"mp9": return "MP9-X"
		"shotgun": return "S12K"
		"awp": return "AWM狙"
		"deagle": return "沙鹰"
		"usp": return "USP-T"
		_: return String(catalog.get("weapons", {}).get(wid, {}).get("name", wid)).left(5)


static func _inv_panel_scale(size: Vector2) -> float:
	return clampf(minf((size.x - 24.0) / 820.0, (size.y - 24.0) / 494.0), 0.60, 1.0)


static func _inv_panel_rect(size: Vector2) -> Rect2:
	var pw := 820.0
	var ph := 494.0
	var sc := _inv_panel_scale(size)
	return Rect2((size.x - pw * sc) * 0.5 / sc, (size.y - ph * sc) * 0.5 / sc, pw, ph)


static func _inv_click_regions(size: Vector2) -> Dictionary:
	var p := _inv_panel_rect(size)
	var col1_x := p.position.x + 20.0
	var col2_x := p.position.x + 258.0
	var col3_x := p.position.x + 586.0
	var out := {"bombs": [], "meds": [], "slots": [], "atts": [], "cosmetics": []}
	for bi in 5:
		out.bombs.append(Rect2(col1_x, p.position.y + 236.0 + float(bi) * 38.0, 218.0, 32.0))
	for si in 3:
		var wy := p.position.y + 72.0 + float(si) * 114.0
		out.slots.append(Rect2(col2_x, wy, 308.0, 56.0))
		out.atts.append([
			Rect2(col2_x + 8.0, wy + 62.0, 92.0, 28.0),
			Rect2(col2_x + 108.0, wy + 62.0, 92.0, 28.0),
			Rect2(col2_x + 208.0, wy + 62.0, 92.0, 28.0),
		])
	for mi in 4:
		out.meds.append(Rect2(col3_x, p.position.y + 72.0 + float(mi) * 50.0, 214.0, 42.0))
	var fy := p.end.y - 44.0
	out.cosmetics = [
		Rect2(p.position.x + 20.0, fy, 36.0, 28.0),   # Skin Prev
		Rect2(p.position.x + 362.0, fy, 36.0, 28.0),  # Skin Next
		Rect2(p.position.x + 422.0, fy, 36.0, 28.0),  # Weapon Paint Prev
		Rect2(p.position.x + 764.0, fy, 36.0, 28.0),  # Weapon Paint Next
	]
	return out


static func draw_inventory_panel(h) -> void:
	var game = h.game
	var br = game.royale
	var inv: CoreBRInventory = br.inv
	var cat: Dictionary = br.br_catalog
	var p := _inv_panel_rect(h.size)
	var sc := _inv_panel_scale(h.size)
	var regs := _inv_click_regions(h.size)

	h.draw_rect(Rect2(Vector2.ZERO, h.size), Color(0.01, 0.03, 0.06, 0.78))
	if sc < 0.999:
		h.draw_set_transform(Vector2.ZERO, 0.0, Vector2(sc, sc))
	h.chamfer_panel(p, Color("06131ff8"), Color(h.MINT, 0.78), h.GOLD, false, 10.0)
	h.text("战术背包与武器改装   ·   TACTICAL LOADOUT", Vector2(p.position.x + 22.0, p.position.y + 32.0), 18, h.GOLD, 0, h.serif, 1)
	var inv_close_tip := "点左上「关闭」退出" if game.is_mobile_ui() else "[B / I / ESC] 关闭"
	h.text("背包容量 Lv%d (%d)   ·   %s" % [inv.backpack_tier, CoreBRInventory.BACKPACK_CAP[clampi(inv.backpack_tier, 0, 3)], inv_close_tip], Vector2(p.end.x - 22.0, p.position.y + 31.0), 12, Color(h.MILK, 0.85), 2, h.ui, 0)
	h.draw_line(Vector2(p.position.x + 18.0, p.position.y + 46.0), Vector2(p.end.x - 18.0, p.position.y + 46.0), Color(h.MINT, 0.30), 1.2)

	# Column 1: Armor & 5 Bombs
	var c1x := p.position.x + 20.0
	h.text("防护装备", Vector2(c1x, p.position.y + 66.0), 13, h.MINT, 0, h.ui, 0)
	var armors := [
		["防弹头盔 Lv%d" % inv.helmet_tier, inv.helmet_hp, CoreBRInventory.HELMET_MAX[maxi(1, inv.helmet_tier)], "爆头减伤 %d%%" % roundi(CoreBRInventory.HELMET_MIT[inv.helmet_tier] * 100.0), inv.helmet_tier],
		["防弹插板 Lv%d" % inv.vest_tier, inv.vest_hp, CoreBRInventory.VEST_MAX[maxi(1, inv.vest_tier)], "躯干减伤 %d%%" % roundi(CoreBRInventory.VEST_MIT[inv.vest_tier] * 100.0), inv.vest_tier],
		["战术背包 Lv%d" % inv.backpack_tier, 100.0 if inv.backpack_tier > 0 else 0.0, 100.0, "容量 %d" % CoreBRInventory.BACKPACK_CAP[inv.backpack_tier], inv.backpack_tier],
	]
	for ai in 3:
		var ar := Rect2(c1x, p.position.y + 74.0 + float(ai) * 46.0, 218.0, 40.0)
		var lv := int(armors[ai][4])
		var ac: Color = Color("ffcf48") if lv == 3 else (Color("d896ff") if lv == 2 else (Color("6cf8ff") if lv == 1 else Color("607080")))
		h.draw_rect(ar, Color("0a1a28dc"))
		h.draw_rect(ar, Color(ac, 0.65), false, 1.1)
		h.text(String(armors[ai][0]), ar.position + Vector2(10.0, 17.0), 13, ac, 0, h.ui, 0)
		h.text(String(armors[ai][3]), Vector2(ar.end.x - 10.0, ar.position.y + 17.0), 11, Color(h.MILK, 0.82), 2, h.ui, 0)
		h.bar(ar.position + Vector2(10.0, 29.0), 198.0, clampf(float(armors[ai][1]) / maxf(1.0, float(armors[ai][2])), 0.0, 1.0), ac, 4.0)

	h.text("五类战术投掷物 (点击切换)", Vector2(c1x, p.position.y + 234.0), 13, h.GOLD, 0, h.ui, 0)
	for bi in 5:
		var bk: String = CoreBRInventory.BOMB_ORDER[bi]
		var br_r: Rect2 = regs.bombs[bi]
		var cnt := int(inv.bombs.get(bk, 0))
		var is_sel := (inv.active_bomb == bk)
		var bc := Color(String(BOMB_COLS[bk]))
		var bname := String(cat.get("throwables", {}).get(bk, {}).get("name", bk))
		h.draw_rect(br_r, Color("142a3ce8") if is_sel else Color("081622c8"))
		h.draw_rect(br_r, bc if is_sel else Color(bc, 0.35), false, 1.4 if is_sel else 1.0)
		h.text(bname, br_r.position + Vector2(10.0, 18.0), 12, bc if cnt > 0 else Color("607080"), 0, h.ui, 0)
		h.text("×%d" % cnt, Vector2(br_r.end.x - 10.0, br_r.position.y + 18.0), 13, h.WHITE if cnt > 0 else Color("607080"), 2, h.letters, 0)

	# Column 2: Primary 1, Primary 2, Sidearm + Live Attachment Buttons
	var c2x := p.position.x + 258.0
	h.text("主副武器与实时配件改装", Vector2(c2x, p.position.y + 66.0), 13, h.MINT, 0, h.ui, 0)
	var entries := [inv.primary_1, inv.primary_2, inv.sidearm]
	var slot_lbls := ["[1] 主武器 1", "[2] 主武器 2", "[3] 副武器手枪"]
	for si in 3:
		var e: Dictionary = entries[si]
		var wy := p.position.y + 72.0 + float(si) * 114.0
		var wr := Rect2(c2x, wy, 308.0, 102.0)
		var is_cur := (inv.active_slot == si + 1)
		h.draw_rect(wr, Color("0f2234e4") if is_cur else Color("081622c8"))
		h.draw_rect(wr, h.GOLD if is_cur else Color(h.MINT, 0.35), false, 1.5 if is_cur else 1.0)
		h.text(slot_lbls[si], wr.position + Vector2(10.0, 18.0), 11, h.GOLD if is_cur else h.MINT, 0, h.ui, 0)
		if e.is_empty():
			h.text("未装备 · 搜寻军备箱获取", wr.position + Vector2(10.0, 44.0), 13, Color("708294"), 0, h.ui, 0)
			continue
		var wid := String(e.get("id", ""))
		var wcfg: Dictionary = cat.get("weapons", {}).get(wid, {})
		h.text(String(wcfg.get("name", wid)), wr.position + Vector2(10.0, 42.0), 15, h.WHITE, 0, h.serif, 1)
		h.text("%d / %d" % [int(e.get("mag", 0)), inv.ammo_reserve_for(e, cat)], Vector2(wr.end.x - 10.0, wr.position.y + 40.0), 15, h.GOLD, 2, h.letters, 0)
		var att_rects: Array = regs.atts[si]
		var opt_t := "倍镜:" + String(OPTIC_NAMES.get(String(e.get("optic", "none")), "机瞄"))
		var muz_t := "枪口:" + String(MUZZLE_NAMES.get(String(e.get("muzzle", "none")), "无"))
		var ext_t := "扩容:已装" if bool(e.get("ext_mag", false)) else ("扩容:可用" if inv.ext_mags_owned > 0 else "扩容:无")
		var att_txts := [opt_t, muz_t, ext_t]
		var att_cols := ["84f8ff", "ffdc78", "6effbe" if bool(e.get("ext_mag", false)) else "90a4b4"]
		for ai in 3:
			var ar: Rect2 = att_rects[ai]
			h.draw_rect(ar, Color("071522e0"))
			h.draw_rect(ar, Color(att_cols[ai], 0.62), false, 1.0)
			h.text(att_txts[ai], Vector2(ar.get_center().x, ar.position.y + 18.0), 11, Color(att_cols[ai]), 1, h.ui, 0)

	# Column 3: Meds (Clickable) + Ammo Reserve Summary
	var c3x := p.position.x + 586.0
	h.text("医疗与能量补给 (点击使用)", Vector2(c3x, p.position.y + 66.0), 13, Color("6effbe"), 0, h.ui, 0)
	var med_rows := [
		["绷带", "+25 生命 · 1.2s", inv.bandages, "84ffeb"],
		["急救包", "+75 生命 / +45甲", inv.first_aids, "68ffbe"],
		["全能医疗箱", "100% 满血满头甲", inv.medkits, "ffcf48"],
		["能量饮料", "+45 能量持续回血", inv.energy_drinks, "ffaa42"],
	]
	for mi in 4:
		var mr: Rect2 = regs.meds[mi]
		var cnt := int(med_rows[mi][2])
		var mc := Color(String(med_rows[mi][3]))
		h.draw_rect(mr, Color("091b28dc"))
		h.draw_rect(mr, Color(mc, 0.72 if cnt > 0 else 0.22), false, 1.1)
		h.text(String(med_rows[mi][0]), mr.position + Vector2(10.0, 17.0), 13, mc if cnt > 0 else Color("607080"), 0, h.ui, 0)
		h.text(String(med_rows[mi][1]), mr.position + Vector2(10.0, 34.0), 11, Color(h.MILK, 0.78), 0, h.ui, 0)
		h.text("×%d" % cnt, Vector2(mr.end.x - 10.0, mr.position.y + 25.0), 15, h.WHITE if cnt > 0 else Color("607080"), 2, h.letters, 0)

	h.text("弹药储备", Vector2(c3x, p.position.y + 292.0), 13, h.GOLD, 0, h.ui, 0)
	var ammo_box := Rect2(c3x, p.position.y + 300.0, 214.0, 114.0)
	h.draw_rect(ammo_box, Color("071522cc"))
	h.draw_rect(ammo_box, Color(h.GOLD, 0.35), false, 1.0)
	var cal_rows := [["5.56mm (M416)", "556"], ["7.62mm (AKM/沙鹰)", "762"], ["9mm (MP9/USP)", "9mm"], ["12GA (S12K霰弹)", "12ga"], [".300马格南 (AWM)", "300"]]
	for ci in cal_rows.size():
		var cy := ammo_box.position.y + 20.0 + float(ci) * 20.0
		h.text(String(cal_rows[ci][0]), Vector2(ammo_box.position.x + 10.0, cy), 11, Color(h.MILK, 0.85), 0, h.ui, 0)
		h.text("%d" % int(inv.ammo.get(String(cal_rows[ci][1]), 0)), Vector2(ammo_box.end.x - 10.0, cy), 12, h.GOLD, 2, h.letters, 0)

	# Bottom Cosmetic Quick-Switcher Strip (Live 10 Character Skins + 12 Weapon Paints mid-match!)
	var fy := p.end.y - 44.0
	h.draw_line(Vector2(p.position.x + 18.0, fy - 10.0), Vector2(p.end.x - 18.0, fy - 10.0), Color(h.MINT, 0.25), 1.0)
	var cos_r: Array = regs.cosmetics
	var sk := SkywakeCosmetics.skin_cfg(int(game.hero.outfit))
	var fn := SkywakeCosmetics.finish_cfg(int(game.hero.finish))
	var mid_sk := Rect2(p.position.x + 60.0, fy, 298.0, 28.0)
	var mid_fn := Rect2(p.position.x + 462.0, fy, 298.0, 28.0)
	h.draw_rect(mid_sk, Color("091b2adc")); h.draw_rect(mid_sk, Color(String(sk.accent), 0.55), false, 1.0)
	h.draw_rect(Rect2(mid_sk.position + Vector2(8.0, 6.0), Vector2(16.0, 16.0)), Color(String(sk.primary)))
	h.draw_rect(Rect2(mid_sk.position + Vector2(26.0, 6.0), Vector2(10.0, 16.0)), Color(String(sk.accent)))
	h.text("人物皮肤 · %s (%d/10)" % [String(sk.name), int(game.hero.outfit) + 1], mid_sk.position + Vector2(44.0, 19.0), 12, h.WHITE, 0, h.ui, 0)
	h.draw_rect(mid_fn, Color("091b2adc")); h.draw_rect(mid_fn, Color(String(fn.glow), 0.55), false, 1.0)
	h.draw_rect(Rect2(mid_fn.position + Vector2(8.0, 6.0), Vector2(16.0, 16.0)), Color(String(fn.primary)))
	h.draw_rect(Rect2(mid_fn.position + Vector2(26.0, 6.0), Vector2(10.0, 16.0)), Color(String(fn.secondary)))
	h.text("枪械涂装 · %s (%d/12)" % [String(fn.name), int(game.hero.finish) + 1], mid_fn.position + Vector2(44.0, 19.0), 12, h.WHITE, 0, h.ui, 0)
	var arrows := ["◀", "▶", "◀", "▶"]
	for ci in 4:
		var cr: Rect2 = cos_r[ci]
		h.draw_rect(cr, Color("0e2538e4"))
		h.draw_rect(cr, Color(h.MINT if ci < 2 else h.GOLD, 0.72), false, 1.0)
		h.text(arrows[ci], Vector2(cr.get_center().x, cr.position.y + 19.0), 12, h.MINT if ci < 2 else h.GOLD, 1, h.ui, 0)
	if sc < 0.999:
		h.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func handle_click(g: Node, raw_pos: Vector2) -> bool:
	if not (g.royale and g.royale.active and g.royale.inventory_open):
		return false
	var br = g.royale
	var sc := _inv_panel_scale(g.hud.size)
	var pos := raw_pos / sc
	var regs := _inv_click_regions(g.hud.size)
	for bi in 5:
		if (regs.bombs[bi] as Rect2).has_point(pos):
			br.inv.active_bomb = CoreBRInventory.BOMB_ORDER[bi]
			br.equip_br_slot(5)
			g.hud.queue_redraw()
			return true
	var med_keys := ["bandage", "first_aid", "medkit", "energy_drink"]
	var med_counts := [br.inv.bandages, br.inv.first_aids, br.inv.medkits, br.inv.energy_drinks]
	for mi in 4:
		if (regs.meds[mi] as Rect2).has_point(pos):
			if int(med_counts[mi]) <= 0:
				if g.sound: g.sound.play("click", -14.0, 0.65)
				g.stunt_toast = "该医疗补给已用尽"
				g.stunt_toast_time = 1.2; g.stunt_toast_col = Color("ff9e68")
				g.hud.queue_redraw()
				return true
			br.toggle_inventory()
			br.use_heal_item(med_keys[mi])
			return true
	for si in 3:
		var att_rects: Array = regs.atts[si]
		if (att_rects[0] as Rect2).has_point(pos):
			if br.equip_br_slot(si + 1): br.cycle_optic()
			g.hud.queue_redraw(); return true
		if (att_rects[1] as Rect2).has_point(pos):
			if br.equip_br_slot(si + 1): br.cycle_muzzle()
			g.hud.queue_redraw(); return true
		if (att_rects[2] as Rect2).has_point(pos):
			if br.equip_br_slot(si + 1): br.toggle_ext_mag()
			g.hud.queue_redraw(); return true
		if (regs.slots[si] as Rect2).has_point(pos):
			br.equip_br_slot(si + 1)
			g.hud.queue_redraw(); return true
	var cos_r: Array = regs.cosmetics
	for ci in 4:
		if (cos_r[ci] as Rect2).has_point(pos):
			if ci < 2:
				var nxt_o := posmod(int(g.hero.outfit) + (-1 if ci == 0 else 1), SkywakeCosmetics.skin_count())
				SkywakeCosmetics.apply_character_skin(g.hero, nxt_o)
				g.remember("outfit", g.hero.outfit)
			else:
				var nxt_f := SkywakeCosmetics.next_unlocked_finish(g.progress, int(g.hero.finish), -1 if ci == 2 else 1)
				g.hero.set_weapon_finish_live(nxt_f)
				g.remember("finish", g.hero.finish)
			if g.sound: g.sound.play("orb" if ci < 2 else "click", -13.0, 1.18)
			g.hud.queue_redraw()
			return true
	if not _inv_panel_rect(g.hud.size).has_point(pos):
		br.toggle_inventory()
		return true
	return true
