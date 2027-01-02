extends RefCounted
## Layer 3 Skywake HUD Projected World Labels, Enemy Nameplates & Living NPC Chatter Bubbles.
## Extracted from hud.gd to enforce the <= 1,200 LOC module ceiling with zero API change.

const Avatar = preload("res://avatar.gd")
const Arena = preload("res://arena.gd")
const Field = preload("res://games/arena_coop/expedition.gd")


static func place_label(h, box: Rect2, blocked: Rect2, used: Array[Rect2], can_shift: bool) -> Rect2:
	if blocked.intersects(box):
		if not can_shift:
			return Rect2()
		box.position.x = blocked.end.x + 3. if box.get_center().x > blocked.get_center().x else blocked.position.x - box.size.x - 3.
	if box.position.x < 4. or box.end.x > h.size.x - 4.:
		return Rect2()
	for attempt in used.size() + 1:
		var original := box.position.y
		for previous in used:
			if box.intersects(previous):
				box.position.y = previous.position.y - box.size.y - 3.
		if box.position.y == original:
			break
	if box.position.y < 58. or box.end.y > h.size.y - 48. or blocked.intersects(box):
		return Rect2()
	if box.position.y < 171. and (box.end.x > h.size.x - 308. or box.position.x < 287.):
		return Rect2()
	used.append(box)
	return box


static func draw_world_labels(h) -> void:
	var game = h.game
	if game.cs_mode and game.cs_mode.active:
		return
	if game.racing:
		h.gate_marker()
	if game.duo.active:
		h.duo_markers()
	var cam: Camera3D = h.get_viewport().get_camera_3d()
	if cam == null:
		cam = game.camera
	var squad: bool = game.arena.visible and game.arena.match_id == Arena.Match.TEAM
	var blocked := Rect2()
	if game.hero.visible:
		var feet := cam.unproject_position(game.hero.position)
		var crown := cam.unproject_position(game.hero.position + Vector3.UP * 2.)
		blocked = Rect2(crown, feet - crown).abs().grow_individual(h.size.y * .067, 12., h.size.y * .067, 12.)
	var used: Array[Rect2] = []
	used.append(Rect2(h.center.x - 245., 76., 490., 96.))
	if game.party.active:
		var field: Field = game.party.field
		for member in field.actors:
			if member == field.local or not member.actor.visible or member.pos.distance_to(game.pos) > 64.:
				continue
			var point := member.actor.position + Vector3.UP * 2.32
			if cam.is_position_behind(point) or not game.duel.unobstructed(cam.position, member.center()):
				continue
			var tag := cam.unproject_position(point)
			if not Rect2(70, 124, h.size.x - 140, h.size.y - 260).has_point(tag):
				continue
			var area := place_label(h, Rect2(tag - Vector2(55, 24), Vector2(110, 40)), blocked, used, true)
			if not area.has_area():
				continue
			tag = area.position + Vector2(55, 24)
			var tint: Color = h.MINT if member.side == field.local.side else Color("ff927a")
			var label: String = ("AI" if member.substitute else "%02d" % (member.seat + 1)) + " · " + Avatar.RUNNERS[member.actor.runner]
			h.nameplate(label, tag, tint)
			h.bar(tag + Vector2(-43., 10.), 86., member.hp / member.max_hp, tint, 4., h.markers)
	for _group_i in 2:
		var actor_list: Array = game.duel.foes if _group_i == 0 else game.duel.allies
		for foe in actor_list:
			if not is_instance_valid(foe) or not foe.visible or foe.flat().distance_to(game.pos) > 47.:
				continue
			if not game.arena.visible and not game.party.active and not foe.ally and not foe.alert and foe.hp >= foe.max_hp and foe.flat().distance_to(game.pos) > 28.:
				continue
			if game.racing and foe.windup <= 0.:
				continue
			var hp_h := 2.10 if foe.kind == 0 else (2.35 if foe.kind == 1 else 2.55)
			var at: Vector3 = foe.position + Vector3.UP * hp_h * foe.scale.y
			if cam.is_position_behind(at):
				continue
			var p := cam.unproject_position(at)
			if not Rect2(Vector2.ZERO, h.size).has_point(p):
				continue
			if (squad or (game.royale and game.royale.active)) and not game.duel.unobstructed(cam.position, foe.center()):
				continue
			var focus: bool = foe == game.duel.marked
			var compact: bool = squad and game.arena.team_size > 3 and not focus and (foe.ally or foe.windup <= 0.)
			if compact and (p.y < 110. or p.x < 28. or p.x > h.size.x - 28.):
				continue
			var half := 58. if foe.kind == 2 else 28.
			var label := ""
			var arch_col: Color = h.MILK
			var in_br_lbl: bool = game.royale != null and game.royale.active
			if compact:
				half = 19.
			elif in_br_lbl:
				label = String(foe.get_meta("royale_name")) if foe.has_meta("royale_name") else ""
			elif focus:
				label = "集火 !" if foe.windup > 0. else "集火"
			elif squad and foe.windup <= 0.:
				label = foe.ROLES[foe.role]
			elif foe.ally:
				label = "队友"
			elif foe.broken > 0.:
				label = "破韧 ×1.55"
			elif foe.windup > 0. and foe.windup <= 0.36:
				label = "✦ 弹反 / 闪避!"
			elif foe.windup > 0.:
				label = "!"
			elif bool(foe.get("sleeping")):
				label = "Zzz 熟睡"
			elif int(foe.get("variant")) == 1 and not bool(foe.get("shield_broken")):
				label = "◈ 霜盾重卫"
				arch_col = Color("6cf8ff")
			elif int(foe.get("variant")) == 2:
				label = "◎ 雷鸣炮手"
				arch_col = Color("ffaa48")
			elif int(foe.get("variant")) == 3:
				label = "⚡ 疾风影刃"
				arch_col = Color("ff68c4")
			elif foe.kind == 1 and int(foe.role) == 2:
				label = "✚ 织愈辅助机"
				arch_col = Color("68ffbe")
			elif foe.kind == 2:
				label = String(foe.get_meta("outer_boss_name")) if foe.has_meta("outer_boss_name") else "垂星之主"
			elif foe.has_meta("royale_name"):
				label = String(foe.get_meta("royale_name"))
			elif game.arena.visible or foe.site == -2:
				label = "守望机兵" if foe.kind == 0 else "巡航侦察机"
			var lift := 7. if compact else 30.
			var box_half: float = half if label.is_empty() else maxf(half, h.ui.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x * 0.5 + 8.)
			var box := Rect2(p - Vector2(box_half + 5., lift), Vector2(box_half * 2. + 10., lift + 6.))
			box = place_label(h, box, blocked, used, foe.alert)
			if not box.has_area():
				continue
			p = Vector2(box.get_center().x, box.position.y + lift)
			if not label.is_empty():
				var dodge_glint := label.begins_with("✦")
				var broken_tag := label.begins_with("破韧")
				var warning := label == "!" or dodge_glint
				var tag_rect := Rect2(box.position, Vector2(box.size.x, 27))
				h.markers.draw_rect(tag_rect, Color(h.INK, .92 if focus or dodge_glint else .78))
				if dodge_glint or broken_tag or arch_col != h.MILK:
					h.markers.draw_rect(tag_rect, h.GOLD if dodge_glint else (h.MINT if broken_tag else Color(arch_col, 0.72)), false, 1.4 if (dodge_glint or broken_tag) else 1.0)
				h.text(label, p + Vector2.UP * 10., 20 if label == "!" else 15, h.GOLD if focus or warning or foe.kind == 2 else (h.MINT if broken_tag else arch_col), 1, h.letters if label == "!" else h.ui, 0, h.markers)
			h.bar(p - Vector2(half, 0), half * 2., foe.hp / foe.max_hp, h.BLUE if foe.ally else h.RED, 4., h.markers)
			if not foe.ally and not compact and not in_br_lbl:
				var p_ratio: float = clampf(foe.broken / 2.65, 0., 1.) if foe.broken > 0. else clampf(foe.poise / maxf(1., foe.max_poise), 0., 1.)
				h.bar(p - Vector2(half, -6.), half * 2., p_ratio, h.MINT if foe.broken > 0. else h.GOLD, 2., h.markers)
			elif in_br_lbl and foe.has_meta("br_shield") and float(foe.get_meta("br_max_shield", 0.0)) > 0.0:
				var sh_r: float = clampf(float(foe.get_meta("br_shield")) / float(foe.get_meta("br_max_shield")), 0.0, 1.0)
				if sh_r > 0.01:
					h.bar(p - Vector2(half, -6.), half * 2., sh_r, Color("5ef6ff"), 2.2, h.markers)
	for ni in game.fx.numbers.size():
		var n = game.fx.numbers[ni]
		if not cam.is_position_behind(n.at):
			var heavy: bool = n.get("heavy", false)
			var pop := 1.0 + 0.34 * exp(-n.age * 16.0)
			var fsz := roundi((28. if heavy else 22.) * pop)
			var offset := Vector2(56. + n.age * 36. + float(ni % 2) * 16., -24. - float(ni) * 26. - n.age * 16.)
			var alpha := 1. - smoothstep(.38, .72, n.age)
			h.text(n.text, cam.unproject_position(n.at) + offset, fsz, Color(n.color, alpha), 1, h.letters, 5 if heavy else 3, h.markers)
	if game.notice_time > 0.0 or game.stunt_toast_time > 0.0:
		used.append(Rect2(20.0, 178.0, 340.0, 126.0))
	if float(game.city_buff_timer) > 0.0 or (game.events and game.events.city_circuit.get("active", false)):
		used.append(Rect2(h.center.x - 230.0, 96.0, 460.0, 74.0))
	var suppress_chatter: bool = game.racing or game.arena.visible or game.party.active or (game.royale != null and game.royale.active)
	var calm_chatter: bool = not suppress_chatter and not game.duel.danger
	var center_keepout := Rect2(h.center.x - 200.0, h.center.y - 135.0, 400.0, 240.0)
	var bubble_shown := false
	if not suppress_chatter and game.world.life:
		var best_c: Dictionary = {}
		var best_dist := 28.0
		var best_sp := Vector2.ZERO
		var best_urgent := false
		for c in game.world.life.citizens:
			var msg: String = c.bubble
			if msg.is_empty():
				continue
			var is_urgent: bool = int(c.state) in [4, 5] or float(c.hit_stagger) > 0.0
			if not is_urgent and not calm_chatter:
				continue
			if game.gliding and not (is_urgent or (c.bubble_col as Color).is_equal_approx(Color("76f7ff"))):
				continue
			var cnode: Node3D = c.node
			if not cnode.is_visible_in_tree():
				continue
			var anchor := cnode.position + Vector3.UP * (2.36 if is_urgent else 2.15)
			var dist := cam.global_position.distance_to(anchor)
			if dist > best_dist or cam.is_position_behind(anchor):
				continue
			var sp := cam.unproject_position(anchor)
			if not Rect2(64., 104., h.size.x - 128., h.size.y - 238.).has_point(sp):
				continue
			if not is_urgent and center_keepout.has_point(sp):
				continue
			if is_urgent and not best_urgent:
				best_dist = dist; best_c = c; best_sp = sp; best_urgent = true
			elif is_urgent == best_urgent and dist < best_dist:
				best_dist = dist; best_c = c; best_sp = sp
		if not best_c.is_empty():
			var label := "%s：%s" % [String(best_c.name), String(best_c.bubble)]
			var tw: float = h.ui.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 24.
			var box: Rect2
			if best_urgent:
				var bx: float = clampf(best_sp.x - tw * 0.5, 72.0, h.size.x - tw - 72.0)
				var by: float = clampf(best_sp.y - 48.0, 114.0, h.size.y - 220.0)
				var raw_box := Rect2(bx, by, tw, 28.0)
				box = place_label(h, raw_box, blocked, used, true)
				if not box.has_area():
					box = raw_box
			else:
				var by_n: float = clampf(best_sp.y - 34.0, 118.0, h.size.y - 210.0)
				box = place_label(h, Rect2(best_sp.x - tw * 0.5, by_n, tw, 28.), blocked, used, true)
			if box.has_area() and (best_urgent or not box.intersects(center_keepout)):
				var fade := clampf(minf(float(best_c.bubble_time) * 1.8, (1.0 - smoothstep(20.0, 28.0, best_dist))), 0.0, 1.0)
				var col: Color = best_c.bubble_col
				h.markers.draw_rect(box, Color(0.03, 0.08, 0.14, 0.88 * fade))
				h.markers.draw_rect(box, Color(col.r, col.g, col.b, 0.68 * fade), false, 1.2)
				h.markers.draw_rect(Rect2(box.position, Vector2(3.0, box.size.y)), Color(col, fade))
				var tip := Vector2(clampf(best_sp.x, box.position.x + 12., box.end.x - 12.), box.end.y)
				h.markers.draw_colored_polygon(PackedVector2Array([tip + Vector2(-5., 0.), tip + Vector2(5., 0.), tip + Vector2(0., 6.)]), Color(0.03, 0.08, 0.14, 0.88 * fade))
				h.text(label, Vector2(box.position.x + 12., box.position.y + 19.), 14, Color(col, fade), 0, h.ui, 0, h.markers)
				bubble_shown = true
	if not suppress_chatter and not game.gliding and not bubble_shown:
		for cpass in 2:
			if bubble_shown:
				break
			if cpass == 0 and not game.world.story:
				continue
			var lst: Array = game.world.story.highway_cars if cpass == 0 else game.world.traffic
			for tc in lst:
				var dmsg: String = String(tc.get("bubble", ""))
				if dmsg.is_empty():
					continue
				var tnode: Node3D = tc.node
				if not is_instance_valid(tnode) or not tnode.is_visible_in_tree():
					continue
				var anchor := tnode.position + Vector3.UP * 2.15
				var dist := cam.global_position.distance_to(anchor)
				if dist > 28.0 or cam.is_position_behind(anchor):
					continue
				var sp := cam.unproject_position(anchor)
				if not Rect2(64., 96., h.size.x - 128., h.size.y - 230.).has_point(sp):
					continue
				if center_keepout.has_point(sp):
					continue
				var label := "%s司机：%s" % [String(tc.get("label", "路人")), dmsg]
				var tw: float = h.ui.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 24.
				var box := place_label(h, Rect2(sp.x - tw * 0.5, sp.y - 34., tw, 28.), blocked, used, true)
				if not box.has_area() or box.intersects(center_keepout):
					continue
				var fade := clampf(minf(float(tc.get("bubble_t", 0.0)) * 1.8, (1.0 - smoothstep(20.0, 28.0, dist))), 0.0, 1.0)
				var col := Color("ffcf68")
				h.markers.draw_rect(box, Color(0.05, 0.08, 0.14, 0.88 * fade))
				h.markers.draw_rect(box, Color(col.r, col.g, col.b, 0.68 * fade), false, 1.1)
				h.markers.draw_rect(Rect2(box.position, Vector2(3.0, box.size.y)), Color(col, fade))
				h.text(label, Vector2(box.position.x + 12., box.position.y + 19.), 14, Color(col, fade), 0, h.ui, 0, h.markers)
				bubble_shown = true
				break
