extends RefCounted
## Layer 3 Skywake HUD Minimap Radar, Underwater Acoustics, Vehicle/Weapon Telemetry & Crosshair.
## Extracted from hud.gd to enforce the <= 1,200 LOC module ceiling with zero API change.

const Terrain = preload("res://games/skywake/terrain.gd")
const Avatar = preload("res://avatar.gd")
const Arena = preload("res://arena.gd")


static func draw_radar(h, p: Vector2) -> void:
	var game = h.game
	var radius := 64. if game.is_mobile_ui() else 83.
	var distance := 159. if not game.driving else 260.
	h.draw_circle(p, radius + 9., Color(h.INK, .89), true, -1., true)
	if game.arena.visible:
		var factor := radius / Arena.RADIUS
		var crowded: bool = game.arena.match_id == Arena.Match.TEAM and game.arena.team_size > 5
		h.draw_arc(p, radius, 0., TAU, 90, h.MILK, 1.7, true)
		for cover in Arena.COVER:
			h.draw_rect(Rect2(p + (cover - Arena.HALF) * factor, Arena.HALF * 2. * factor), Color(h.MILK, .29))
		for foe in game.duel.foes:
			if foe.hp <= 0.:
				continue
			var dot: Vector2 = p + (foe.flat() - Arena.CENTER) * factor
			h.draw_circle(dot, 5. if crowded else 7., h.INK)
			h.draw_circle(dot, 3.5 if crowded else 5., h.RED)
			if foe == game.duel.marked:
				h.draw_arc(dot, 9., 0., TAU, 24, h.GOLD, 2., true)
		if game.duel.order == game.duel.Order.GUARD:
			h.draw_arc(p + (game.duel.guard - Arena.CENTER) * factor, 6. * factor, 0., TAU, 32, h.MINT, 1.5, true)
		for mate in game.duel.allies:
			if mate.hp <= 0.:
				continue
			var dot: Vector2 = p + (mate.flat() - Arena.CENTER) * factor
			h.diamond(dot, 7. if crowded else 10., h.INK)
			h.diamond(dot, 5. if crowded else 7., h.BLUE)
		if game.duo.active:
			var trial = game.duo.trial
			if not trial.open:
				for index in 2:
					var seal: Vector2 = p + (trial.pad_at(index) - Arena.CENTER) * factor
					h.draw_arc(seal, trial.RADIUS * factor, 0., TAU, 24, Color(trial.COLORS[index]), 2., true)
			for target_at in trial.targets:
				h.draw_circle(p + (target_at - Arena.CENTER) * factor, trial.BLAST_RADIUS * factor, Color(h.RED, .68))
			var partner: Vector3 = game.duo.partner.position
			h.diamond(p + (Vector2(partner.x, partner.z) - Arena.CENTER) * factor, 8., h.MINT)
		if game.party.active:
			h.party_marks(p, Arena.CENTER, factor, radius)
		h.arrow(p + (game.pos - Arena.CENTER) * factor, game.yaw)
		var clk_s: String = game.clock_text(game.arena.elapsed)
		var clk_w: float = h.letters.get_string_size(clk_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 22.
		var clk_y := p.y + radius + 12.
		h.chamfer_panel(Rect2(p.x - clk_w * 0.5, clk_y, clk_w, 22.), Color("05121ec4"), Color(h.MINT, 0.30), Color.TRANSPARENT, false, 5.0)
		h.text(clk_s, Vector2(p.x, clk_y + 16.), 15, h.MILK, 1, h.letters, 1)
		return
	var circle := PackedVector2Array()
	var uvs := PackedVector2Array()
	var c_segs := 36 if h._fast_hud else 72
	for i in c_segs:
		var dir := Vector2.from_angle(TAU * i / float(c_segs))
		circle.append(p + dir * radius)
		uvs.append((game.pos + dir * distance) / Terrain.SPAN + Vector2(.5, .5))
	h.draw_polygon(circle, PackedColorArray([Color(.9, .94, .91, .94)]), uvs, game.world.map_texture)
	if h._road_cache_map != game.world.map_id or h._road_cache.is_empty():
		h._road_cache_map = game.world.map_id
		h._road_cache.clear()
		var raw_pts: PackedVector2Array = game.world.track.get_baked_points()
		var stride := maxi(1, raw_pts.size() / 320)
		for ri in range(0, raw_pts.size(), stride):
			h._road_cache.append(raw_pts[ri])
	var r_scale := radius / distance
	var road_seg := PackedVector2Array()
	var dist_sq := (distance * 0.98) * (distance * 0.98)
	for pt in h._road_cache:
		var delta: Vector2 = pt - game.pos
		if delta.length_squared() < dist_sq:
			road_seg.append(p + delta * r_scale)
		elif road_seg.size() > 1:
			h.draw_polyline(road_seg, Color("071522bb"), 5.2, true)
			h.draw_polyline(road_seg, Color("f2e4b8ee"), 2.4, true)
			road_seg.clear()
		else:
			road_seg.clear()
	if road_seg.size() > 1:
		h.draw_polyline(road_seg, Color("071522bb"), 5.2, true)
		h.draw_polyline(road_seg, Color("f2e4b8ee"), 2.4, true)
	for sk in Terrain.SKY_ISLANDS:
		var sk_off: Vector2 = Vector2(sk.pos) - game.pos
		if sk_off.length() < distance + float(sk.r):
			h.draw_clipped_circle(p + sk_off * r_scale, float(sk.r) * r_scale, p, radius - 2.0, Color("72f6ff", 0.72), 1.6)
	var cam_dir := Vector2.UP.rotated(-game.yaw)
	var fov_l := p + cam_dir.rotated(-0.44) * (radius * 0.44)
	var fov_r := p + cam_dir.rotated(0.44) * (radius * 0.44)
	h.draw_colored_polygon(PackedVector2Array([p, fov_l, fov_r]), Color(h.MINT, 0.14))
	if game.racing:
		var route := PackedVector2Array()
		for point: Vector2 in game.race_route:
			var delta: Vector2 = point - game.pos
			if delta.length() < distance:
				route.append(p + delta * radius / distance)
			elif not route.is_empty():
				break
		if route.size() > 1:
			h.draw_polyline(route, h.INK, 6., true)
			h.draw_polyline(route, h.MINT, 3., true)
	h.draw_arc(p, radius + 4., 0., TAU, 40 if h._fast_hud else 90, Color(h.MILK, .77), 1.7, true)
	if not h._fast_hud:
		for i in 24:
			var v := Vector2.from_angle(i * TAU / 24.)
			h.stroke(p + v * (radius - 1.), p + v * (radius + (5. if i % 6 == 0 else 2.)), h.MILK, 1.25)
	h.text("N", p + Vector2.UP * (radius + 11.), 17, h.GOLD, 1, h.letters)
	var in_br_rad: bool = game.royale != null and game.royale.active
	if not in_br_rad:
		for foe in game.duel.foes:
			if foe.hp <= 0. or not foe.visible:
				continue
			var offset: Vector2 = foe.flat() - game.pos
			if offset.length() > distance:
				continue
			var dot := p + offset * radius / distance
			h.draw_circle(dot, 5.4, h.INK)
			h.draw_circle(dot, 3.78, h.RED)
	else:
		# Fair BR sound radar pings (replaces 159m permanent wallhack enemy dots with timed gunfire/footstep signatures!)
		var scale_p := radius / distance
		for sp in game.royale.sound_pings:
			var soff: Vector2 = Vector2(sp.pos) - game.pos
			var sd := soff.length()
			if sd > distance * 1.15:
				continue
			var fade := clampf(float(sp.t) / float(sp.get("dur", 1.8)), 0.0, 1.0)
			var sdot := p + soff.limit_length(distance - 4.0) * scale_p
			var is_gun := String(sp.kind) == "gun"
			var scol := Color("ff6238", fade) if is_gun else Color("ffd268", fade * 0.85)
			h.draw_arc(sdot, (4.5 + (1.0 - fade) * 7.5) if is_gun else (3.5 + (1.0 - fade) * 4.5), 0.0, TAU, 16, scol, 2.0 if is_gun else 1.4, true)
			h.draw_circle(sdot, 3.2 if is_gun else 2.2, scol)
	for shard in game.shards:
		if not shard.visible:
			continue
		var offset: Vector2 = Vector2(shard.position.x, shard.position.z) - game.pos
		if offset.length() < distance:
			h.diamond(p + offset * radius / distance, 4., h.MINT)
	if game.royale and game.royale.active:
		var br = game.royale
		var scale_f := radius / distance
		var zc: Vector2 = p + (br.zone_center - game.pos) * scale_f
		var zr: float = br.zone_radius * scale_f
		h.draw_clipped_circle(zc, zr, p, radius - 1.5, Color("c86eff", 0.94), 2.4)
		var nc: Vector2 = p + (br.next_center - game.pos) * scale_f
		var nr: float = br.next_radius * scale_f
		if nr > 1.:
			h.draw_clipped_circle(nc, nr, p, radius - 1.5, Color(h.WHITE, 0.88), 1.6)
		var hc: Vector2 = p + (br.hot_zone_center - game.pos) * scale_f
		h.draw_clipped_circle(hc, br.hot_zone_radius * scale_f, p, radius - 1.5, Color("ff9e38", 0.72), 1.8)
		for box in br.loot_boxes:
			if box.opened:
				continue
			var boff: Vector2 = Vector2(box.pos.x, box.pos.z) - game.pos
			if boff.length() < distance:
				var bcol := Color("ffcf48") if int(box.tier) == 2 else (Color("d482ff") if int(box.tier) == 1 else Color("5ef4ff"))
				h.diamond(p + boff * scale_f, 5.2 if box.airdrop else 3.2, bcol)
			elif box.airdrop:
				var edge_pt: Vector2 = p + boff.normalized() * (radius - 4.0)
				h.diamond(edge_pt, 6.2, h.INK)
				h.diamond(edge_pt, 4.5, h.GOLD)
	elif game.world.story != null and not game.party.active:
		for t in game.world.story.terminals:
			var off: Vector2 = Vector2(t.pos.x, t.pos.z) - game.pos
			if off.length() < distance:
				var dot: Vector2 = p + off * radius / distance
				h.draw_rect(Rect2(dot - Vector2(3.5, 3.5), Vector2(7., 7.)), Color("5ef4eb", 0.45 if t.used else 0.96))
		for c in game.world.story.cafes:
			var off: Vector2 = Vector2(c.pos.x, c.pos.z) - game.pos
			if off.length() < distance:
				h.draw_circle(p + off * radius / distance, 4.0, Color("ffbe62"))
		for tr in game.world.story.speed_traps:
			var off: Vector2 = tr.xz - game.pos
			if off.length() < distance:
				h.diamond(p + off * radius / distance, 4.2, h.GOLD)
	if not game.party.active and not (game.royale and game.royale.active):
		if game.interiors:
			var need_gar: bool = (game.wanted != null and game.wanted.stars > 0) or (game.car != null and float(game.car.integrity) < 55.0)
			for iz in game.interiors.zones:
				var ic: Vector3 = iz.center
				var ioff: Vector2 = Vector2(ic.x, ic.z) - game.pos
				var is_gar: bool = String(iz.kind) == "garage"
				if ioff.length() < distance or (is_gar and need_gar):
					var idot: Vector2 = p + (ioff * radius / distance).limit_length(radius - 5.0)
					if is_gar:
						var gp: float = 0.65 + 0.35 * sin(h.animation * 7.5)
						var gcol := Color(h.GOLD, gp) if need_gar else Color("5ef8ff")
						h.draw_rect(Rect2(idot - Vector2(5.5, 5.5), Vector2(11.0, 11.0)), Color(h.INK, 0.92))
						h.draw_rect(Rect2(idot - Vector2(3.8, 3.8), Vector2(7.6, 7.6)), gcol)
						if need_gar:
							h.draw_arc(idot, 8.2, 0.0, TAU, 20, Color(h.GOLD, gp), 1.6, true)
					elif String(iz.kind) == "mart":
						h.draw_rect(Rect2(idot - Vector2(5.0, 5.0), Vector2(10.0, 10.0)), Color(h.INK, 0.90))
						h.draw_rect(Rect2(idot - Vector2(3.5, 3.5), Vector2(7.0, 7.0)), Color("5effb4"))
					elif String(iz.kind) == "safehouse":
						h.draw_rect(Rect2(idot - Vector2(5.0, 5.0), Vector2(10.0, 10.0)), Color(h.INK, 0.90))
						h.draw_rect(Rect2(idot - Vector2(3.5, 3.5), Vector2(7.0, 7.0)), Color("d698ff"))
					else:
						h.draw_circle(idot, 5.2, Color(h.INK, 0.88))
						h.draw_circle(idot, 3.6, Color("ffd484"))
		if game.survival:
			for sp in game.survival.pots:
				var pc3: Vector3 = sp.pos
				var poff: Vector2 = Vector2(pc3.x, pc3.z) - game.pos
				if poff.length() < distance:
					h.diamond(p + poff * radius / distance, 4.6, Color("ff8c38"))
		if game.chemistry:
			for ch in game.chemistry.camp_chests:
				if bool(ch.opened):
					continue
				var cc3: Vector3 = ch.pos
				var coff: Vector2 = Vector2(cc3.x, cc3.z) - game.pos
				if coff.length() < distance:
					var cdot: Vector2 = p + coff * radius / distance
					h.draw_rect(Rect2(cdot - Vector2(4.2, 4.2), Vector2(8.4, 8.4)), Color("ffe068") if bool(ch.unlocked) else Color("ff3b30"))
		if game.shrines and not game.shrines.shrine.is_empty():
			var sh_xz: Vector2 = game.shrines.shrine.xz
			var sh_off: Vector2 = sh_xz - game.pos
			if sh_off.length() < distance:
				var sdot: Vector2 = p + sh_off * radius / distance
				h.diamond(sdot, 6.2, Color("5ef8ff"))
				h.diamond(sdot, 3.2, h.GOLD)
		if game.chemistry:
			for pz in [game.chemistry.circuit_puzzle, game.chemistry.brazier_puzzle]:
				if not pz.is_empty() and not bool(pz.get("solved", true)):
					var pc: Vector3 = pz.center
					var poff: Vector2 = Vector2(pc.x, pc.z) - game.pos
					if poff.length() < distance:
						var pdot: Vector2 = p + poff * radius / distance
						h.draw_arc(pdot, 5.6, 0.0, TAU, 18, Color("64f8ff"), 1.6, true)
						h.diamond(pdot, 3.2, h.GOLD)
		if game.wanted and game.wanted.stars > 0:
			var pcol := Color("ff3242") if game.wanted.siren_flash > 0.5 else Color("369aff")
			for pc in game.wanted.cruisers:
				var poff: Vector2 = Vector2(pc.pos) - game.pos
				var pdot: Vector2 = p + (poff * radius / distance).limit_length(radius - 5.0)
				h.draw_circle(pdot, 5.8, h.INK)
				h.draw_circle(pdot, 4.0, pcol)
			if not game.wanted.roadblock.is_empty() and not bool(game.wanted.roadblock.get("breached", false)):
				var roff: Vector2 = Vector2(game.wanted.roadblock.center) - game.pos
				if roff.length() < distance:
					var rdot: Vector2 = p + roff * radius / distance
					h.draw_rect(Rect2(rdot - Vector2(6.5, 3.0), Vector2(13.0, 6.0)), Color("ff7828"))
					h.draw_rect(Rect2(rdot - Vector2(6.5, 3.0), Vector2(13.0, 6.0)), h.WHITE, false, 1.0)
			if not game.wanted.heli.is_empty() and not bool(game.wanted.heli.get("crashing", false)):
				var hpos3: Vector3 = game.wanted.heli.pos
				var hoff: Vector2 = Vector2(hpos3.x, hpos3.z) - game.pos
				var hdot: Vector2 = p + (hoff * radius / distance).limit_length(radius - 6.0)
				h.draw_circle(hdot, 7.2, Color(h.INK, 0.92))
				var spin: float = h.animation * 9.0
				for b_i in 2:
					var bv := Vector2.from_angle(spin + float(b_i) * PI * 0.5) * 6.5
					h.stroke(hdot - bv, hdot + bv, h.WHITE, 2.0)
				h.draw_circle(hdot, 3.0, pcol)
	if game.party.active:
		h.party_marks(p, game.pos, radius / distance, radius)
	else:
		if not game.driving:
			var car: Vector2 = game.car.flat() - game.pos
			if car.length() < distance and car.length() > 16.:
				var dot := p + car * radius / distance
				h.draw_rect(Rect2(dot - Vector2(5, 4), Vector2(10, 8)), Color("e63640"))
		if game.boat and game.boat.visible and not game.boating:
			var bp: Vector2 = game.boat.flat() - game.pos
			if bp.length() < distance and bp.length() > 14.:
				h.diamond(p + bp * radius / distance, 5.2, h.MINT)
	var target: Vector2 = game.target()
	if target.is_finite():
		h.marker(p + ((target - game.pos) * radius / distance).limit_length(radius - 4.), false)
	h.arrow(p, game.car.yaw if game.driving else (game.boat.yaw if game.boating else game.yaw))
	var hour: float = game.world.hour
	var eye_loc: Vector3 = game.car.position if game.driving else (game.boat.position if game.boating else game.hero.position)
	var bname: String = game.world.ecology.biome_name(eye_loc, game.world.underwater_active) if game.world.ecology else ""
	var wname: String = game.world.weather_name() if game.world.has_method("weather_name") else game.world.WEATHER_NAMES[game.world.weather]
	var stamp_txt := "%02d:%02d · %s · %s" % [floori(hour), int(fmod(hour, 1.) * 60.), wname, bname] if not bname.is_empty() else "%02d:%02d · %s" % [floori(hour), int(fmod(hour, 1.) * 60.), wname]
	var is_mob_rad: bool = game.is_mobile_ui()
	var st_w: float = h.ui.get_string_size(stamp_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 20.
	var st_y: float = (p.y + 78.) if is_mob_rad else (p.y + 102.)
	var st_x: float = minf(p.x - st_w * 0.5, h.size.x - st_w - 14.) if is_mob_rad else (p.x - st_w * 0.5)
	h.chamfer_panel(Rect2(st_x, st_y, st_w, 22.), Color("05121ec4"), Color(h.MINT, 0.28), Color.TRANSPARENT, false, 5.0)
	h.text(stamp_txt, Vector2(st_x + st_w * 0.5, st_y + 16.), 13, h.WHITE, 1, h.ui, 2)
	if game.survival and not game.arena.visible and not game.party.active and not (game.royale and game.royale.active):
		var tc: float = float(game.survival.temp_c)
		var ts: int = int(game.survival.temp_state)
		var t_col := Color("64d4ff") if ts < 0 else (Color("ff7038") if ts > 0 else Color("72f6b8"))
		var t_lbl := "极寒" if ts < 0 else ("灼热" if ts > 0 else "适宜")
		var temp_s := "%d°C  %s" % [roundi(tc), t_lbl]
		var buff_tags: Array[String] = []
		if float(game.survival.cold_resist_t) > 0.5:
			buff_tags.append("抗寒%ds" % ceili(float(game.survival.cold_resist_t)))
		if float(game.survival.heat_resist_t) > 0.5:
			buff_tags.append("耐热%ds" % ceili(float(game.survival.heat_resist_t)))
		if float(game.survival.atk_boost_t) > 0.5:
			buff_tags.append("强攻+28%%")
		if float(game.survival.bonus_shield) > 0.5:
			buff_tags.append("护盾+%d" % roundi(float(game.survival.bonus_shield)))
		var full_s := temp_s if buff_tags.is_empty() else (temp_s + " · " + " ".join(buff_tags))
		var tw_t: float = h.ui.get_string_size(full_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 22.
		var tbox_y: float = (st_y + 26.) if is_mob_rad else (p.y - 134.)
		var tbox := Rect2(h.size.x - tw_t - (14. if is_mob_rad else 22.), tbox_y, tw_t, 24.)
		h.draw_rect(tbox, Color("061420dc"))
		h.draw_rect(Rect2(tbox.end.x - 3.0, tbox.position.y, 3.0, tbox.size.y), t_col)
		h.draw_rect(tbox, Color(t_col, 0.72), false, 1.1)
		h.text(full_s, Vector2(tbox.get_center().x - 2., tbox.position.y + 16.), 12, t_col, 1, h.ui, 0)


static func draw_underwater_overlay(h) -> void:
	var game = h.game
	var depth := maxf(0., Terrain.SEA - game.altitude)
	var ubox_l := Rect2(28., 196., 246., 66.)
	h.chamfer_panel(ubox_l, Color("041a28c2"), Color(h.MINT, 0.55), h.MINT, false, 7.0)
	h.text("OCEAN DIVE  /  ACOUSTICS", Vector2(42., 215.), 12, h.MINT, 0, h.letters, 1)
	h.text("深海潜行", Vector2(42., 240.), 20, h.WHITE, 0, h.serif, 1)
	var o2_pct := clampf(game.oxygen / 100.0, 0.0, 1.0)
	h.bar(Vector2(142., 234.), 114., o2_pct, Color("ff5c4c") if o2_pct < 0.25 else Color("68f0ff"), 4.5)
	h.text("O2 %d%%" % roundi(game.oxygen), Vector2(256., 254.), 12, Color("ff8c7a") if o2_pct < 0.25 else Color("86f8ff"), 2, h.letters, 0)
	var hz := roundi(148. + 24. * sin(h.animation * 1.6) + depth * 1.8)
	var ubox_r := Rect2(h.size.x - 246., 178., 224., 34.)
	h.chamfer_panel(ubox_r, Color("041a28c6"), Color(h.MINT, 0.52), h.MINT, true, 6.0)
	h.text("DEPTH  %.1f m   /   %d Hz" % [depth, hz], Vector2(ubox_r.end.x - 14., ubox_r.position.y + 22.), 14, h.MINT, 2, h.letters, 1)
	var has_comms_u: bool = game.world.story != null and not game.world.story.active_line.is_empty() and game.world.story.line_timer > 0.0
	if not has_comms_u:
		var base := Vector2(h.center.x, h.size.y - 84.)
		for i in range(-28, 29):
			var env := exp(-float(i * i) / 260.)
			var amp: float = (4. + 16. * absf(sin(float(i) * .42 + h.animation * 4.5) * cos(float(i) * .19 - h.animation * 2.1))) * env
			var x := base.x + float(i) * 6.2
			h.stroke(Vector2(x, base.y - amp), Vector2(x, base.y + amp), Color(h.MINT, .72), 2.2)


static func draw_weapon(h) -> void:
	var game = h.game
	var mob_w: bool = game.is_mobile_ui()
	var p: Vector2 = Vector2(h.center.x - 110., h.size.y - 96.) if mob_w else Vector2(78., h.size.y - 82.)
	if game.boating:
		var kmh := roundi(absf(game.boat.speed) * 3.6)
		var kts := roundi(absf(game.boat.speed) * 1.944)
		var bpod_x: float = clampf(h.center.x - 153., 290., h.size.x - 710.) if mob_w else 28.
		var pod := Rect2(bpod_x, h.size.y - 152., 306., 126.)
		h.chamfer_panel(pod, Color("051320dc"), Color(h.MINT, 0.56), h.MINT, false, 8.0)
		var dial_c := Vector2(pod.position.x + 62., pod.position.y + 64.)
		var spd_pct := clampf(absf(game.boat.speed) / 34.0, 0.05, 1.0)
		h.draw_circle(dial_c, 46., Color("040e18d8"))
		h.draw_arc(dial_c, 44., PI * 0.78, PI * 2.22, 36, Color(h.MILK, 0.16), 5.0, true)
		h.draw_arc(dial_c, 44., PI * 0.78, PI * 0.78 + PI * 1.44 * spd_pct, 36, h.GOLD if game.boat.boosting else h.MINT, 5.0, true)
		h.text("%03d" % kmh, dial_c + Vector2(0., 8.), 28, h.WHITE, 1, h.letters, 2)
		h.text("KM/H", dial_c + Vector2(0., 26.), 11, h.MINT, 1, h.letters, 0)
		var rx := pod.position.x + 122.
		h.text("苍穹快艇  ·  " + ("水翼推进" if game.boat.boosting else "破浪巡航"), Vector2(rx, pod.position.y + 28.), 13, h.MINT, 0, h.ui, 1)
		h.text("%02d KTS   ·   海洋水翼" % kts, Vector2(rx, pod.position.y + 52.), 13, h.GOLD, 0, h.letters, 1)
		h.bar(Vector2(rx, pod.position.y + 72.), 166., game.boat.juice / 100., h.GOLD if game.boat.boosting else h.MINT, 5.)
		var b_idle := "待命 · 按右侧「加速」启航" if mob_w else "待命 · 按 W 破浪启航"
		h.text("可直航 5 座外海大陆" if kmh > 10 else b_idle, Vector2(rx, pod.position.y + 104.), 12, Color(h.MILK, .92), 0, h.ui, 1)
		return
	if game.driving:
		var spd_ms: float = absf(float(game.car.speed))
		var kmh := roundi(spd_ms * 3.6)
		var alt := maxi(0, roundi(game.car.position.y - Terrain.SEA))
		var gear_txt := "FLY" if game.car.aero_mode else ("R" if game.car.speed < -0.5 else ("N" if spd_ms < 0.6 else ("D5" if spd_ms >= 52. else ("D4" if spd_ms >= 38. else ("D3" if spd_ms >= 26. else ("D2" if spd_ms >= 14. else "D1"))))))
		var g_lo := 50. if spd_ms >= 52. else (36. if spd_ms >= 38. else (24. if spd_ms >= 26. else (12. if spd_ms >= 14. else 0.)))
		var g_hi := 84. if spd_ms >= 52. else (56. if spd_ms >= 38. else (40. if spd_ms >= 26. else (28. if spd_ms >= 14. else 15.)))
		var rpm_pct := clampf((spd_ms - g_lo) / maxf(1., g_hi - g_lo), 0.08, 1.0) if spd_ms > 0.6 else 0.08
		var rpm_col: Color = Color("ff4c42") if rpm_pct > 0.86 else (h.GOLD if rpm_pct > 0.65 else h.MINT)
		var cpod_x: float = clampf(h.center.x - 164., 296., h.size.x - 710.) if mob_w else 28.
		var pod := Rect2(cpod_x, h.size.y - 164., 328., 138.)
		h.chamfer_panel(pod, Color("05121ee2"), Color(h.MINT if game.car.aero_mode else h.GOLD, 0.56), h.MINT if game.car.aero_mode else h.GOLD, false, 9.0)
		var dial_c := Vector2(pod.position.x + 64., pod.position.y + 70.)
		h.draw_circle(dial_c, 48., Color("030b14e0"))
		h.draw_arc(dial_c, 46., PI * 0.78, PI * 2.22, 42, Color(h.MILK, 0.16), 5.5, true)
		h.draw_arc(dial_c, 46., PI * 0.78, PI * 0.78 + (PI * 1.44) * rpm_pct, 42, rpm_col, 5.5, true)
		h.text("%03d" % kmh, dial_c + Vector2(0., 7.), 29, h.WHITE, 1, h.letters, 2)
		h.text("KM/H", dial_c + Vector2(0., 25.), 11, h.MINT, 1, h.letters, 0)
		var rx := pod.position.x + 126.
		var rw := pod.end.x - rx - 14.
		var v_title: String = String(game.car.chassis_label) + " · " + ("飞行" if game.car.aero_mode else ("警笛" if (game.car.chassis_kind == "police" and game.car.police_siren_on) else "巡航"))
		var v_col: Color = Color("78c8ff") if (game.car.chassis_kind == "police" and game.car.police_siren_on) else (h.MINT if game.car.aero_mode else h.WHITE)
		h.text(v_title, Vector2(rx, pod.position.y + 24.), 13, v_col, 0, h.ui, 1)
		var gbox := Rect2(pod.end.x - 54., pod.position.y + 8., 42., 22.)
		h.draw_rect(gbox, Color("071724ee"))
		h.draw_rect(gbox, Color(h.MINT if game.car.aero_mode else h.GOLD, 0.82), false, 1.2)
		h.text(gear_txt, Vector2(gbox.get_center().x, gbox.position.y + 16.), 13, h.MINT if game.car.aero_mode else h.GOLD, 1, h.letters, 0)
		h.text("ALT +%03d m" % alt, Vector2(rx, pod.position.y + 46.), 12, Color(h.MILK, .88), 0, h.letters, 1)
		h.bar(Vector2(rx, pod.position.y + 58.), rw, rpm_pct, rpm_col, 3.5)
		var energy := Vector2(rx, pod.position.y + 72.)
		h.bar(energy, rw, game.car.juice / 100., h.GOLD if game.car.boost_recovering else h.MINT, 4.5)
		if game.car.boost_recovering and not game.car.boosting:
			var tick: Vector2 = energy + Vector2.RIGHT * (rw * 0.01 * game.car.BOOST_RESUME)
			h.stroke(tick - Vector2.DOWN * 5., tick + Vector2.DOWN * 5., h.WHITE, 2.)
		var status := "巡航"
		if game.car.aero_mode:
			status = "超频推进" if game.car.boosting else "悬停巡航"
		elif game.car.drifting:
			status = "漂移甩尾"
		elif game.car.braking:
			status = "制动"
		elif game.car.speed < -.5:
			status = "倒车"
		elif game.car.boosting:
			status = "氮气超频"
		elif absf(game.car.speed) < .5:
			status = "待命"
		if game.car.boost_recovering and not game.car.boosting:
			status += " · 充能"
		if game.car.on_ice and not game.car.aero_mode:
			status += " · 极地冰面"
		h.text(status, Vector2(rx, pod.position.y + 98.), 12, Color("9ce8ff") if game.car.on_ice else Color(h.MILK, .90), 0, h.ui, 1)
		var hp_car: float = float(game.car.integrity) if game.car else 100.0
		if game.royale and game.royale.active:
			var br = game.royale
			var ch_ratio := clampf(float(br.car_hp) / float(br.car_max_hp), 0.0, 1.0)
			var ch_col: Color = Color("62ffaa") if ch_ratio > 0.5 else (h.GOLD if ch_ratio > 0.25 else Color("ff4c42"))
			h.bar(Vector2(rx, pod.position.y + 114.), rw, ch_ratio, ch_col, 4.)
			h.text("耐久 %d%%" % roundi(ch_ratio * 100.0), Vector2(pod.end.x - 14., pod.position.y + 128.), 11, ch_col, 2, h.letters, 0)
		elif hp_car < 99.5:
			var hc: Color = h.RED if hp_car < 30.0 else (h.GOLD if hp_car < 55.0 else h.MINT)
			h.bar(Vector2(rx, pod.position.y + 114.), rw, hp_car / 100.0, hc, 4.0)
			h.text("车损 %d%%" % roundi(hp_car), Vector2(pod.end.x - 14., pod.position.y + 128.), 11, hc, 2, h.ui, 0)
		elif game.world.story != null and game.world.story.radio_index < 3 and game.world.story.radio_toast_timer <= 0.0:
			var rst: Dictionary = game.world.story.RADIO_STATIONS[game.world.story.radio_index]
			var r_fmt := "%s %s" if mob_w else "♪ %s %s (X)"
			h.text(r_fmt % [String(rst.freq), String(rst.name)], Vector2(rx, pod.position.y + 122.), 12, Color(String(rst.accent)), 0, h.ui, 0)
		return
	if game.royale != null and game.royale.active:
		RoyaleInventoryHUD.draw_br_loadout_hud(h)
		return
	if game.gliding:
		var alt := maxi(0, roundi(game.altitude - Terrain.SEA))
		h.text("GLIDE   ·   %02d M/S   ·   ALT +%03d m" % [roundi(game.velocity.length()), alt], p + Vector2(-34, -58), 14, h.MINT, 0, h.letters, 1)
		if game.world.ecology and game.world.ecology.sandstorm_tailwind().length_squared() > 0.25:
			h.text("沙暴顺风 · 滑翔加速 +68%", p + Vector2(-34, -78), 13, Color("ffcf68"), 0, h.ui, 1)
	var id: int = game.hero.selected
	var c := Color(Avatar.COLORS[id])
	h.draw_circle(p, 40., Color(h.INK, .71), true, -1., true)
	var remaining: float = game.duel.cooldown / game.duel.DELAY[id]
	if id == Avatar.BELL:
		remaining = game.duel.ward_cooldown / game.duel.WARD_RECHARGE
	h.draw_arc(p, 36., -PI * .5, 1.5 * PI - TAU * clampf(remaining, 0., 1.), 52, c, 2.23, true)
	if id == 0:
		h.stroke(p + Vector2(-16, 19), p + Vector2(16, -19), h.MILK, 4.)
		h.stroke(p + Vector2(-16, 1), p + Vector2(0, 15), h.GOLD, 3.)
		h.stroke(p + Vector2(-5, 9), p + Vector2(16, -19), c, 2.)
	elif id == 1:
		h.draw_arc(p - Vector2(8, 0), 23., -1.31, 1.31, 20, h.GOLD, 3., true)
		h.stroke(p + Vector2(-2, -22), p + Vector2(-2, 22), h.MILK)
		h.stroke(p + Vector2(-18, 0), p + Vector2(21, 0), h.MILK, 3.)
	elif id == 2:
		for i in 4:
			h.stroke(p + Vector2(i * 8 - 12, -14), p + Vector2(i * 8 - 12, 3), h.MILK, 6.)
		h.stroke(p + Vector2(-13, 10), p + Vector2(14, 10), c, 6.)
	elif id == Avatar.ORBIT:
		h.draw_arc(p, 17., 0., TAU, 36, h.MILK, 2., true)
		for spoke in 3:
			h.diamond(p + Vector2.UP.rotated(spoke * TAU / 3.) * 17., 8., c)
		h.diamond(p, 8., h.GOLD, false)
	elif id == Avatar.BELL:
		h.draw_arc(p, 14., PI, TAU, 24, h.MILK, 3., true)
		for side in [-1., 1.]:
			h.stroke(p + Vector2(side * 14, 0), p + Vector2(side * 18, 11), h.MILK, 3.)
		h.stroke(p + Vector2(-20, 11), p + Vector2(20, 11), c, 3.)
		h.diamond(p + Vector2.DOWN * 17., 5., h.GOLD)
	elif id == 3:
		h.stroke(p + Vector2(-20, 8), p + Vector2(18, -8), h.MILK, 4.2)
		h.stroke(p + Vector2(-4, 1), p + Vector2(20, -9), c, 2.2)
		h.stroke(p + Vector2(-8, 4), p + Vector2(-5, 16), h.MILK, 3.6)
		h.stroke(p + Vector2(2, -1), p + Vector2(6, 9), h.GOLD, 2.4)
	elif id == 4:
		h.stroke(p + Vector2(-20, 10), p + Vector2(16, -10), h.MILK, 5.0)
		h.stroke(p + Vector2(-12, 11), p + Vector2(20, -6), c, 3.2)
		h.stroke(p + Vector2(-15, 9), p + Vector2(-20, 18), h.GOLD, 4.0)
		h.draw_circle(p + Vector2(20, -9), 3.2, c)
	else:
		h.stroke(p + Vector2(-22, 12), p + Vector2(22, -14), h.MILK, 3.2)
		h.stroke(p + Vector2(-18, 4), p + Vector2(22, -18), c, 2.4)
		h.stroke(p + Vector2(-14, 15), p + Vector2(24, -7), c, 2.4)
		h.diamond(p + Vector2(-10, 5), 6.5, h.GOLD)
	var is_t2: bool = game.royale.has_tier2(id) if (game.royale and game.royale.active) else (false if (game.duo.active or game.party.active) else game.progress.has_weapon_tier2(id))
	var w_title: String = Avatar.NAMES[id] + ("  II" if is_t2 else "")
	h.text(w_title, p + Vector2(57, -2), 25, h.GOLD if is_t2 else h.MILK, 0, h.serif)
	if game.royale and game.royale.active:
		var ammo_lbl := "∞  READY" if id in [0, 2, 6, 7] else ("30 / ∞" if id == 3 else ("8 / ∞" if id == 4 else ("5 / ∞" if id == 5 else "12 / ∞")))
		var ammo_r := Rect2(p.x + 216., p.y - 24., 86., 24.)
		h.draw_rect(ammo_r, Color("071824d8"))
		h.draw_rect(ammo_r, Color(h.GOLD if is_t2 else h.MINT, 0.72), false, 1.1)
		h.text(ammo_lbl, Vector2(ammo_r.get_center().x, ammo_r.position.y + 17.), 13, h.GOLD if is_t2 else h.WHITE, 1, h.letters, 0)
	if not (game.royale and game.royale.active) and not game.party.active and not game.duo.active:
		var cb_idx := clampi(game.progress.core_build, 0, game.CORE_BUILDS.size() - 1)
		var cb: Dictionary = game.CORE_BUILDS[cb_idx]
		var cb_col := Color(String(cb.col))
		var proc_f: float = clampf(game.core_proc_flash, 0.0, 1.0)
		var cb_txt := "✦ " + String(cb.name)
		var cb_w: float = h.ui.get_string_size(cb_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 18.
		var cb_r := Rect2(p.x + 57., p.y - 46., cb_w, 22.)
		h.draw_rect(cb_r, Color(cb_col.r * 0.25, cb_col.g * 0.25, cb_col.b * 0.25, 0.72 + proc_f * 0.24) if proc_f > 0.05 else Color("061320b8"))
		h.draw_rect(cb_r, Color(h.GOLD if proc_f > 0.05 else cb_col, 0.55 + proc_f * 0.45), false, 1.2 + proc_f * 0.8)
		h.text(cb_txt, Vector2(cb_r.position.x + 9., cb_r.position.y + 15.), 12, h.WHITE if proc_f > 0.1 else cb_col, 0, h.ui, 0)
		if game.chemistry and not game.arena.visible and not game.is_mobile_ui():
			var g_cnt: int = int(game.chemistry.grenades)
			var gr_txt := "X 手雷 ×%d" % g_cnt
			var gr_w: float = h.ui.get_string_size(gr_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 16.
			var gr_r := Rect2(cb_r.end.x + 8., cb_r.position.y, gr_w, 22.)
			h.draw_rect(gr_r, Color("071520c8"))
			h.draw_rect(gr_r, Color("ff8c42" if g_cnt > 0 else "607080", 0.72), false, 1.1)
			h.text(gr_txt, Vector2(gr_r.position.x + 8., gr_r.position.y + 15.), 12, Color("ffbe78") if g_cnt > 0 else Color("788894"), 0, h.ui, 0)
	for slot in Avatar.NAMES.size():
		h.diamond(p + Vector2(65 + slot * 19, 21), 6.8 if slot == id else 4.65, c if slot == id else Color(h.INK, .81))
	var effect: String = Avatar.TYPES[id]
	if id == Avatar.BELL and remaining > 0.:
		effect = "冷却  %.1f s" % game.duel.ward_cooldown
	if game.is_mobile_ui():
		h.text(effect, p + Vector2(-34, 59), 15, h.MILK)
	else:
		h.text("1 – 8", p + Vector2(-34, 59), 16, h.MINT, 0, h.letters)
		h.text("切换   /   " + effect, p + Vector2(15, 59), 16, h.MILK)
	if game.royale and game.royale.active:
		var br = game.royale
		if not game.is_mobile_ui():
			var bp := p + Vector2(-36., -92. if not game.gliding else -118.)
			var pill_m := Rect2(bp, Vector2(106., 28.))
			var pill_g := Rect2(bp + Vector2(112., 0.), Vector2(102., 28.))
			var pill_s := Rect2(bp + Vector2(220., 0.), Vector2(118., 28.))
			h.draw_rect(pill_m, Color("071822cc"))
			h.draw_rect(pill_m, Color("6effcc" if br.medkits > 0 else "607080", 0.65), false, 1.1)
			h.text("X 医疗 ×%d" % br.medkits, pill_m.position + Vector2(53., 19.), 12, Color("86ffe0") if br.medkits > 0 else Color("788894"), 1, h.ui, 0)
			h.draw_rect(pill_g, Color("071822cc"))
			h.draw_rect(pill_g, Color("ff9e58" if br.grenades > 0 else "607080", 0.65), false, 1.1)
			h.text("C 手雷 ×%d" % br.grenades, pill_g.position + Vector2(51., 19.), 12, Color("ffbe78") if br.grenades > 0 else Color("788894"), 1, h.ui, 0)
			h.draw_rect(pill_s, Color("071822cc"))
			h.draw_rect(pill_s, Color("86f8ff" if br.smokes > 0 else "607080", 0.65), false, 1.1)
			h.text("Shift+C 烟 ×%d" % br.smokes, pill_s.position + Vector2(59., 19.), 12, Color("9ef8ff") if br.smokes > 0 else Color("788894"), 1, h.ui, 0)
		if float(br.heal_cast) > 0.0:
			var pct := clampf(1.0 - float(br.heal_cast) / float(br.heal_total), 0.0, 1.0)
			var cc: Vector2 = h.center + Vector2(0., 76.)
			h.draw_circle(cc, 34., Color(0.03, 0.09, 0.14, 0.80))
			h.draw_arc(cc, 30., 0., TAU, 48, Color(1., 1., 1., 0.16), 4.0, true)
			h.draw_arc(cc, 30., -PI * 0.5, -PI * 0.5 + TAU * pct, 48, Color("68ffce"), 4.6, true)
			h.text("%.1fs" % float(br.heal_cast), cc + Vector2(0., 6.), 15, h.WHITE, 1, h.letters, 1)
			h.text("正在使用战术医疗护盾包...", cc + Vector2(0., 52.), 14, Color("84ffeb"), 1, h.ui, 1)


static func draw_hit_feedback(h) -> void:
	## Draws hitmarker / crimson headshot X / cyan BR shield-crack pulse (works BOTH hipfire AND over 1.5x/4x/8x ADS scopes!).
	var game = h.game
	for i in 4:
		var d := Vector2.from_angle(i * PI * .5)
		if game.duel.headshot_mark > 0.:
			var hsm := clampf(game.duel.headshot_mark / .28, 0., 1.)
			var hd := d.rotated(PI * .25)
			h.stroke(h.center + hd * (8. + (1. - hsm) * 5.), h.center + hd * (22. + hsm * 9.), Color(h.INK, 0.72 * hsm), 4.8)
			h.stroke(h.center + hd * (8. + (1. - hsm) * 5.), h.center + hd * (22. + hsm * 9.), Color("ff4438", hsm), 3.0)
		elif game.duel.hit_mark > 0.:
			var hm := clampf(game.duel.hit_mark / .22, 0., 1.)
			var hd2 := d.rotated(PI * .25)
			var inner := 7. + (1. - hm) * 4.
			var outer := 16. + hm * 7.
			h.stroke(h.center + hd2 * inner, h.center + hd2 * outer, Color(h.INK, .62 * hm), 4.2)
			h.stroke(h.center + hd2 * inner, h.center + hd2 * outer, Color(h.GOLD, hm), 2.6)
	if game.royale and game.royale.active and float(game.royale.shield_crack_mark) > 0.01:
		var scm: float = clampf(float(game.royale.shield_crack_mark) / 0.34, 0.0, 1.0)
		h.diamond(h.center, 18.0 + (1.0 - scm) * 14.0, Color("5ef6ff", scm * 0.92), false)
		h.draw_arc(h.center, 22.0 + (1.0 - scm) * 10.0, 0.0, TAU, 32, Color("5ef6ff", scm * 0.72), 2.2, true)
		h.text("破甲!", h.center + Vector2(0.0, -30.0), 13, Color("7cf8ff", scm), 1, h.ui, 2)


static func draw_crosshair(h) -> void:
	var game = h.game
	var in_br_x: bool = game.royale != null and game.royale.active
	var move_sp: float = clampf(game.velocity.length() * (0.45 if game.crouching else (0.20 if game.prone else 1.05)), 0.0, 10.0) if in_br_x else 0.0
	var br_bloom: float = clampf(float(game.royale.fire_cd) * 30.0, 0.0, 12.0) + move_sp + (6.0 if not game.grounded else 0.0) if in_br_x else 0.0
	var gap: float = (6.5 + br_bloom) if in_br_x else (7. + game.duel.cooldown * 12.)
	h.draw_circle(h.center, 3.2, Color(h.INK, .90))
	h.draw_circle(h.center, 1.8, h.WHITE)
	for i in 4:
		var d := Vector2.from_angle(i * PI * .5)
		h.stroke(h.center + d * gap, h.center + d * (gap + 7.), Color(h.INK, .86), 4.0)
		h.stroke(h.center + d * gap, h.center + d * (gap + 7.), h.WHITE, 1.9)
	draw_hit_feedback(h)
	if game.duel.charge > 0.:
		h.draw_arc(h.center, 23., -PI * .5, TAU * game.duel.charge - PI * .5, 46, Color("ff8c32") if game.duel.arrow_fire else (Color("64f8ff") if game.duel.arrow_volt else h.GOLD), 2.5, true)
	if not game.driving and game.hero.selected == 1 and (game.duel.arrow_fire or game.duel.arrow_volt):
		var etxt := "烈焰火箭 · 远程引燃" if game.duel.arrow_fire else "雷鸣星矢 · 导电连锁"
		var ecol := Color("ff9442") if game.duel.arrow_fire else Color("64f8ff")
		h.text(etxt, h.center + Vector2(0.0, 44.0), 12, ecol, 1, h.ui, 1)
	elif game.driving and game.aim and not game.racing:
		h.text("车载射击 READY", h.center + Vector2(0.0, 38.0), 12, Color("ffdc86"), 1, h.ui, 1)
