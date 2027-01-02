extends RefCounted

const Island = preload("res://island.gd")

static func clamp_map_pan(h):
	var max_pan := Island.HALF * maxf(0.0, 1.0 - 1.0 / maxf(1.0, h.map_zoom))
	h.map_pan = h.map_pan.clamp(Vector2(-max_pan, -max_pan), Vector2(max_pan, max_pan))

static func reset_view(h):
	h.map_zoom = 1.0
	h.map_pan = Vector2.ZERO
	h.map_drag = false
	h.map_dragged = false

static func screen_to_world(h, scr: Vector2) -> Vector2:
	var rect: Rect2 = h.map_rect()
	var span := Island.SPAN / maxf(1.0, h.map_zoom)
	return (h.map_pan + (scr - rect.get_center()) * span / rect.size.x).clamp(Vector2.ONE * -Island.EDGE, Vector2.ONE * Island.EDGE)

static func world_to_screen(h, pos: Vector2) -> Vector2:
	var rect: Rect2 = h.map_rect()
	var span := Island.SPAN / maxf(1.0, h.map_zoom)
	return rect.get_center() + (pos - h.map_pan) * rect.size.x / span

static func zoom(h, factor: float, mouse: Vector2):
	var rect: Rect2 = h.map_rect()
	if not rect.has_point(mouse): return
	var before_w := screen_to_world(h, mouse)
	h.map_zoom = clampf(float(h.map_zoom) * factor, 1.0, 4.5)
	var span: float = Island.SPAN / float(h.map_zoom)
	h.map_pan = before_w - (mouse - rect.get_center()) * span / rect.size.x
	clamp_map_pan(h)

static func begin_drag(h, mouse: Vector2):
	if not h.map_rect().has_point(mouse): return
	h.map_drag = true
	h.map_dragged = false
	h.map_drag_start = mouse
	h.map_pan_start = h.map_pan

static func drag(h, mouse: Vector2):
	if not h.map_drag: return
	var delta: Vector2 = mouse - h.map_drag_start
	if delta.length() > 5.0: h.map_dragged = true
	if float(h.map_zoom) <= 1.01: return
	var rect: Rect2 = h.map_rect()
	var span: float = Island.SPAN / float(h.map_zoom)
	h.map_pan = h.map_pan_start - delta * span / rect.size.x
	clamp_map_pan(h)

static func end_drag(h) -> bool:
	var was: bool = h.map_dragged
	h.map_drag = false
	h.map_dragged = false
	return was

static func target_at(h, mouse: Vector2) -> int:
	var closest := -1
	var distance := mouse.distance_to(world_to_screen(h, Island.START))
	for id in Island.SITES.size():
		var gap := mouse.distance_to(world_to_screen(h, Island.SITES[id]))
		if gap < distance:
			closest = id
			distance = gap
	return closest if distance < 17. else -2

static func scale_rect(h) -> Rect2:
	var rect: Rect2 = h.map_rect()
	var span := Island.SPAN / maxf(1.0, h.map_zoom)
	var meters := 250.0 if h.map_zoom >= 3.2 else (500.0 if h.map_zoom >= 1.8 else 1000.0)
	var length := rect.size.x * meters / span
	return Rect2(rect.end - Vector2(length + 24., 28.), Vector2(length, 3.))

static func pick(h, mouse: Vector2):
	var rect: Rect2 = h.map_rect()
	if not rect.has_point(mouse): return
	var g = h.game
	if g.royale and g.royale.active:
		g.pin = screen_to_world(h, mouse)
		g.switch(g.Mode.PLAY)
		return
	var closest := target_at(h, mouse)
	if closest >= -1:
		if closest < 0 or closest in g.progress.lit: g.travel(closest)
		else:
			g.pin = Island.SITES[closest]
			g.switch(g.Mode.PLAY)
		return
	if g.events and not g.party.active:
		for ob in g.events.outer_beacons:
			var op := world_to_screen(h, Vector2(ob.xz))
			if mouse.distance_to(op) < 18.0:
				if ob.unlocked:
					if g.wanted and g.wanted.stars > 0:
						g.notify("警方通缉追捕中无法快速传送！请先甩开追兵", 2.6)
						g.switch(g.Mode.PLAY)
						return
					if g.racing or (g.missions and not String(g.missions.active_job).is_empty()) or (g.events and (not g.events.street.is_empty() or g.events.city_circuit.get("active", false))):
						g.notify("计时任务或竞速进行中无法传送，请先完成或取消", 2.6)
						g.switch(g.Mode.PLAY)
						return
					var dest := Vector2(ob.xz) + Vector2(6.0, 6.0)
					g.relocate(dest)
					var park_p: Vector2 = g.safe_spot(dest + Vector2(6.0, -4.0), 1.84, 5.2)
					if park_p.is_finite(): g.car.park(g.world, park_p, g.yaw)
					g.switch(g.Mode.PLAY)
					g.fx.pulse(g.hero.position + Vector3.UP * 0.6, "64fbff", 10.0)
					g.sound.play("orb", -10., 1.18)
					g.notify("已传送至外海大陆 · %s" % String(ob.name), 3.0)
				else:
					g.pin = Vector2(ob.xz)
					g.switch(g.Mode.PLAY)
				return
	g.pin = screen_to_world(h, mouse)
	g.switch(g.Mode.PLAY)

static func draw_chart(h):
	var g = h.game
	h.draw_rect(Rect2(Vector2.ZERO, h.size), Color("071b29ea"))
	var root := Vector2(h.size.x * .055, h.center.y - 249.)
	var title_fs := clampi(roundi((h.map_rect().position.x - root.x - 16.0) / 9.2), 22, 36)
	h.text("风屿全境 · " + Island.MAP_SHORT[g.world.map_id], root, title_fs, h.MILK, 0, h.serif, 0)
	var km := Island.SPAN / 1000.
	h.text("%.2f KM × %.2f KM   /   %.1f KM²" % [km, km, km * km], root + Vector2(2, 36), 14, h.GOLD, 0, h.letters, 0)
	var rows := ["启程地 · 点击返回", "已共鸣 · 点击传送", "待点亮 · 点击追踪", "风晶 · 永久强化", "环岛赛道 · %.2f km" % (g.world.track.get_baked_length() / 1000.)]
	if g.party.active:
		rows[3] = "队友 · 实时位置"
		rows[4] = "共游中时间继续流动"
	for i in rows.size():
		var at := root + Vector2(15., 104. + i * 42.)
		if i == 0: h.draw_circle(at, 7., h.WHITE)
		elif i in [1, 2]: h.marker(at, i == 1)
		elif i == 3: h.diamond(at, 6., h.MINT)
		else: h.stroke(at - Vector2(9, 0), at + Vector2(9, 0), h.GOLD, 3.)
		h.text(rows[i], at + Vector2(29, 6), 18, h.MILK, 0, h.ui, 0)
	if g.party.active:
		var member = g.party.field.local
		var label := "点击起点或已点亮的风塔传送"
		if member.hp <= 0.: label = "重新集结中，暂时无法传送"
		elif member.recovery > 0.: label = "受击后还需 %d 秒才能传送" % ceili(member.recovery)
		elif g.party.pending_travel: label = "正在确认传送地点…"
		h.text(label, root + Vector2(0, 331), 17, h.GOLD)
	else:
		h.text("个人最佳   " + (g.clock_text(g.progress.best) if g.progress.best > 0. else "未完赛"), root + Vector2(0, 331), 17, h.GOLD)
	if g.is_mobile_ui():
		h.text("双指捏合 / +/- 缩放 %.1f×  ·  拖拽平移" % h.map_zoom, root + Vector2(0, 388), 15, h.MINT)
		h.text("点按标记 / 传送  ·  左上角复位或返回", root + Vector2(0, 431), 16, h.MILK)
	else:
		h.text("滚轮缩放 %.1f×  ·  拖拽平移" % h.map_zoom, root + Vector2(0, 388), 15, h.MINT)
		h.text("左键标记/传送  ·  右键复位", root + Vector2(0, 431), 16, h.MILK)
		h.text("Tab / M / Esc    返回" if (g.royale and g.royale.active) else "M  /  Esc    返回", root + Vector2(0, 474), 18, h.MINT)
	var rect: Rect2 = h.map_rect()
	var tex_sz := Vector2(g.world.map_texture.get_size()) if g.world.map_texture else Vector2(512., 512.)
	var vis_span: float = Island.SPAN / maxf(1.0, float(h.map_zoom))
	var uv_min: Vector2 = (h.map_pan - Vector2.ONE * (vis_span * 0.5) + Vector2.ONE * Island.HALF) / Island.SPAN
	var uv_size := Vector2.ONE * (vis_span / Island.SPAN)
	var src_r := Rect2(uv_min * tex_sz, uv_size * tex_sz)
	h.draw_texture_rect_region(g.world.map_texture, rect, src_r)
	h.draw_rect(rect, Color(h.GOLD, .87), false, 2., true)
	var in_rect := func(p_pt: Vector2) -> bool:
		return rect.grow(-4.0).has_point(p_pt)
	var target := target_at(h, h.get_local_mouse_position())
	var available: bool = not g.party.active or (g.party.field.local.hp > 0. and g.party.field.local.recovery <= 0.)
	var prompt := "传送" if available else "暂不可传送"
	for s in g.shards:
		if s.visible:
			var sp_sh := world_to_screen(h, Vector2(s.position.x, s.position.z))
			if in_rect.call(sp_sh): h.diamond(sp_sh, 4.7, h.MINT)
	if g.events and not g.party.active and not (g.royale and g.royale.active):
		for ob in g.events.outer_beacons:
			var op := world_to_screen(h, Vector2(ob.xz))
			if in_rect.call(op): h.marker(op, bool(ob.unlocked))
		if g.events.rescue.get("active", false):
			var rp := world_to_screen(h, Vector2(g.events.rescue.xz))
			if in_rect.call(rp):
				h.draw_circle(rp, 7.5, Color("ff4238", 0.35))
				h.draw_circle(rp, 4.2, Color("ff5c4c"))
	if g.world.story != null and not g.party.active and not (g.royale and g.royale.active):
		for tr in g.world.story.speed_traps:
			var tp := world_to_screen(h, tr.xz)
			if in_rect.call(tp):
				h.diamond(tp, 5.2, Color(h.INK, 0.8))
				h.diamond(tp, 3.6, h.GOLD)
		for c in g.world.story.cafes:
			var cp := world_to_screen(h, Vector2(c.pos.x, c.pos.z))
			if in_rect.call(cp):
				h.draw_circle(cp, 5.5, Color(h.INK, 0.85))
				h.draw_circle(cp, 3.8, Color("ffbe62"))
		for t in g.world.story.terminals:
			var ep := world_to_screen(h, Vector2(t.pos.x, t.pos.z))
			if in_rect.call(ep):
				h.draw_rect(Rect2(ep - Vector2(5., 5.), Vector2(10., 10.)), Color(h.INK, 0.85))
				h.draw_rect(Rect2(ep - Vector2(3.5, 3.5), Vector2(7., 7.)), Color("5ef4eb", 0.45 if t.used else 1.0))
	if not g.party.active and not g.driving and g.car and g.car.visible:
		var cp_car := world_to_screen(h, g.car.flat())
		if in_rect.call(cp_car):
			h.draw_rect(Rect2(cp_car - Vector2(5., 3.5), Vector2(10., 7.)), Color("e63640"))
	var placed_boxes: Array[Rect2] = []
	var place_atlas_label := func(lbl: String, anchor_p: Vector2, pref_dy: float, fsize: int, col: Color, border_col: Color, required := true):
		if not in_rect.call(anchor_p): return
		var tw: float = h.ui.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x + 14.
		var th := float(fsize) + 6.
		var candidates := [
			Vector2(0., pref_dy), Vector2(0., -pref_dy),
			Vector2(tw * 0.5 + 14., 0.), Vector2(-tw * 0.5 - 14., 0.),
			Vector2(tw * 0.5 + 12., pref_dy), Vector2(-tw * 0.5 - 12., pref_dy),
			Vector2(tw * 0.5 + 12., -pref_dy), Vector2(-tw * 0.5 - 12., -pref_dy),
			Vector2(0., pref_dy + 22.), Vector2(0., -pref_dy - 22.),
			Vector2(tw * 0.5 + 18., pref_dy * 1.45), Vector2(-tw * 0.5 - 18., pref_dy * 1.45),
		]
		var chosen := Vector2.INF
		for cand in candidates:
			var cp: Vector2 = anchor_p + cand
			var bx := Rect2(cp.x - tw * 0.5, cp.y - th * 0.5, tw, th)
			if bx.position.x < rect.position.x + 5. or bx.end.x > rect.end.x - 5. or bx.position.y < rect.position.y + 5. or bx.end.y > rect.end.y - 5.:
				continue
			var hit := false
			for pb in placed_boxes:
				if pb.intersects(bx.grow(3.5)):
					hit = true
					break
			if not hit:
				chosen = cp
				break
		if not chosen.is_finite():
			if not required: return
			chosen = Vector2(clampf(anchor_p.x, rect.position.x + tw * 0.5 + 6., rect.end.x - tw * 0.5 - 6.), clampf(anchor_p.y + pref_dy, rect.position.y + th * 0.5 + 6., rect.end.y - th * 0.5 - 6.))
		var final_box := Rect2(chosen.x - tw * 0.5, chosen.y - th * 0.5, tw, th)
		placed_boxes.append(final_box)
		if chosen.distance_to(anchor_p) > absf(pref_dy) + 8.0:
			h.draw_line(anchor_p, chosen, Color(border_col.r, border_col.g, border_col.b, 0.55), 1.0, true)
		h.draw_rect(final_box, Color("061320d8"))
		h.draw_rect(final_box, border_col, false, 1.0)
		h.text(lbl, Vector2(chosen.x, chosen.y + float(fsize) * 0.34), fsize, col, 1, h.ui, 0)
	for i in Island.SITES.size():
		var p := world_to_screen(h, Island.SITES[i])
		if in_rect.call(p):
			h.marker(p, i in g.progress.lit)
			var hovered := target == i
			place_atlas_label.call(g.world.site_name(i), p, -22., 15 if hovered else 13, h.GOLD if hovered else h.WHITE, Color(h.GOLD if hovered else h.MINT, 0.65), true)
			if hovered and not (g.royale and g.royale.active):
				h.text(prompt if i in g.progress.lit else "追踪", p + Vector2(0, 52 if i == 0 else 39), 15, h.MILK, 1)
	for isle in Island.OUTER_ISLES:
		var ip := world_to_screen(h, isle.pos)
		place_atlas_label.call(String(isle.name), ip, 24., 13, Color("fff0c8"), Color(h.GOLD, 0.52), true)
	for sk in Island.SKY_ISLANDS:
		var sp := world_to_screen(h, sk.pos)
		if in_rect.call(sp):
			h.draw_arc(sp, 7.5, 0., TAU, 24, Color("76f7ff", 0.92), 1.6, true)
			place_atlas_label.call(String(sk.name), sp, -20., 11, Color("8cf8ff"), Color("76f7ff", 0.48), false)
	if not g.party.active and not (g.royale and g.royale.active):
		if g.interiors:
			for iz in g.interiors.zones:
				var ic: Vector3 = iz.center
				var ip_z := world_to_screen(h, Vector2(ic.x, ic.z))
				if not in_rect.call(ip_z): continue
				var is_gar: bool = String(iz.kind) == "garage"
				var is_mart: bool = String(iz.kind) == "mart"
				var is_safe: bool = String(iz.kind) == "safehouse"
				h.draw_rect(Rect2(ip_z - Vector2(5.5, 5.5), Vector2(11.0, 11.0)), Color(h.INK, 0.90))
				h.draw_rect(Rect2(ip_z - Vector2(3.8, 3.8), Vector2(7.6, 7.6)), Color("5ef8ff") if is_gar else (Color("5effb4") if is_mart else (Color("d698ff") if is_safe else Color("ffd484"))))
				if h.map_zoom >= 1.45:
					var z_lbl := "赤隼车库" if is_gar else ("24H 便利店" if is_mart else ("海景安全屋" if is_safe else "风铃室内厅"))
					place_atlas_label.call(z_lbl, ip_z, 18., 11, Color("6ef8ff") if is_gar else (Color("68ffc0") if is_mart else (Color("d698ff") if is_safe else Color("ffd484"))), Color(h.GOLD, 0.55), false)
		if g.shrines and not g.shrines.shrine.is_empty():
			var sh_p := world_to_screen(h, g.shrines.shrine.xz)
			if in_rect.call(sh_p):
				h.diamond(sh_p, 7.2, Color("5ef8ff"))
				h.diamond(sh_p, 3.8, h.GOLD)
				place_atlas_label.call("风纹古神庙", sh_p, -18., 11, Color("6ef8ff"), Color("5ef8ff", 0.65), false)
		if g.chemistry:
			for pz_info in [[g.chemistry.circuit_puzzle, "导电共鸣阵"], [g.chemistry.brazier_puzzle, "海岬圣火环"]]:
				var pz: Dictionary = pz_info[0]
				if not pz.is_empty() and not bool(pz.get("solved", true)):
					var pc: Vector3 = pz.center
					var pp_z := world_to_screen(h, Vector2(pc.x, pc.z))
					if in_rect.call(pp_z):
						h.draw_arc(pp_z, 6.2, 0.0, TAU, 20, Color("64f8ff"), 1.6, true)
						h.diamond(pp_z, 3.6, h.GOLD)
						if h.map_zoom >= 1.45:
							place_atlas_label.call(String(pz_info[1]), pp_z, -18., 11, Color("ffe278"), Color("64f8ff", 0.58), false)
	if g.boat and g.boat.visible:
		var b_map := world_to_screen(h, g.boat.flat())
		if in_rect.call(b_map): h.diamond(b_map, 6.2, h.MINT)
	var mpos: Vector2 = h.get_local_mouse_position()
	var hover_title := ""
	var hover_sub := ""
	var hover_tag := ""
	var hover_col: Color = h.MINT
	var show_open_tips: bool = not (g.royale and g.royale.active) and not g.party.active
	if show_open_tips and g.events:
		for ob in g.events.outer_beacons:
			var op := world_to_screen(h, Vector2(ob.xz))
			if mpos.distance_to(op) < 22.0:
				var bid: int = int(ob.id)
				var boss_d: Dictionary = g.events.outer_bosses[bid] if bid < g.events.outer_bosses.size() else {}
				hover_title = String(ob.name)
				hover_sub = ("已解锁 · 点击直达传送" if ob.unlocked else "未解锁 · 点击追踪导航")
				if not boss_d.is_empty():
					hover_tag = ("镇岛领主已讨伐 · 漆面「%s」已解锁" if boss_d.defeated else "镇岛领主：%s  (掉落: %s)") % ([String(boss_d.paint_name)] if boss_d.defeated else [String(boss_d.name), String(boss_d.paint_name)])
				hover_col = h.MINT if ob.unlocked else h.GOLD
				break
	if show_open_tips and hover_title.is_empty() and g.interiors and g.interiors.visible:
		for iz in g.interiors.zones:
			var ic: Vector3 = iz.center
			if mpos.distance_to(world_to_screen(h, Vector2(ic.x, ic.z))) < 16.0:
				hover_title = String(iz.name)
				hover_sub = String(iz.sub)
				hover_tag = "无缝可进入立体室内空间 · 双指缩放定位" if g.is_mobile_ui() else "无缝可进入立体室内空间 · 滚轮放大定位"
				hover_col = h.GOLD
				break
	if show_open_tips and hover_title.is_empty() and g.shrines and g.shrines.visible and not g.shrines.shrine.is_empty():
		if mpos.distance_to(world_to_screen(h, g.shrines.shrine.xz)) < 16.0:
			hover_title = "风纹古神庙"
			hover_sub = "已通关 · 祝福永久生效" if bool(g.shrines.shrine.get("claimed", false)) else "物理机关解谜神庙 · 通关 +15 上限生命"
			hover_col = Color("5ef8ff")
	if show_open_tips and hover_title.is_empty():
		for sk in Island.SKY_ISLANDS:
			if mpos.distance_to(world_to_screen(h, sk.pos)) < 18.0:
				hover_title = "天空浮岛 · " + String(sk.name)
				hover_sub = "海拔 +%dm · 沿青色气流柱滑翔登岛" % roundi(float(sk.y))
				hover_tag = "含高空星晶遗物 (+120 币)"
				hover_col = Color("86f8ff")
				break
	if not hover_title.is_empty():
		var cw := 284.
		var ch := 76. if not hover_tag.is_empty() else 54.
		var cx := clampf(mpos.x + 18., 16., h.size.x - cw - 16.)
		var cy := clampf(mpos.y - ch * 0.5, 16., h.size.y - ch - 16.)
		var hbox := Rect2(cx, cy, cw, ch)
		h.draw_rect(hbox, Color("071522eb"))
		h.draw_rect(hbox, Color(hover_col, 0.80), false, 1.3)
		h.draw_rect(Rect2(hbox.position, Vector2(3.5, hbox.size.y)), hover_col)
		h.text(hover_title, Vector2(cx + 14., cy + 21.), 15, h.WHITE, 0, h.serif, 0)
		h.text(hover_sub, Vector2(cx + 14., cy + 41.), 12, hover_col, 0, h.ui, 0)
		if not hover_tag.is_empty():
			h.text(hover_tag, Vector2(cx + 14., cy + 61.), 12, Color(h.MILK, 0.88), 0, h.ui, 0)
	if g.royale and g.royale.active:
		var br = g.royale
		var zc := world_to_screen(h, br.zone_center)
		var zr: float = br.zone_radius * rect.size.x / vis_span
		h.draw_arc(zc, zr, 0., TAU, 96, Color("d47aff", 0.95), 2.8, true)
		var nc := world_to_screen(h, br.next_center)
		var nr: float = br.next_radius * rect.size.x / vis_span
		if nr > 1.5: h.draw_arc(nc, nr, 0., TAU, 72, h.WHITE, 2.0, true)
		for box in br.loot_boxes:
			if box.opened: continue
			if box.airdrop or int(box.tier) == 2:
				var bp := world_to_screen(h, Vector2(box.pos.x, box.pos.z))
				if in_rect.call(bp):
					h.diamond(bp, 8.0 if box.airdrop else 5.0, h.GOLD)
					if box.airdrop: h.text("空投", bp + Vector2(0, -12), 13, h.GOLD, 1, h.ui, 2)
	var st_p := world_to_screen(h, Island.START)
	if in_rect.call(st_p) and not (g.royale and g.royale.active):
		h.draw_circle(st_p, 7., h.WHITE)
		if target == -1: h.text("启程地 · " + prompt, st_p + Vector2(0, 36), 15, h.GOLD, 1)
	if g.party.active: h.party_marks(rect.get_center(), h.map_pan, rect.size.x / vis_span, rect.size.x * 0.5 - 6.)
	if g.pin.is_finite():
		var pin_p := world_to_screen(h, g.pin)
		if in_rect.call(pin_p): h.diamond(pin_p, 17., h.GOLD, false)
	var hero_mp := world_to_screen(h, g.pos)
	if in_rect.call(hero_mp): h.arrow(hero_mp, g.yaw)
	h.text("N", Vector2(rect.end.x - 24., rect.position.y + 33.), 21, h.MILK, 1, h.letters)
	var scale_bar := scale_rect(h)
	var scale_lbl := "250 m" if h.map_zoom >= 3.2 else ("500 m" if h.map_zoom >= 1.8 else "1 km")
	h.stroke(scale_bar.position, scale_bar.position + Vector2.RIGHT * scale_bar.size.x, h.WHITE, scale_bar.size.y)
	h.text(scale_lbl, scale_bar.position + Vector2(0, -12), 14, h.MILK, 0, h.letters)
