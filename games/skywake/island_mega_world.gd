extends RefCounted
## Layer 3 Skywake Mega-World Builder: Cross-Sea Bridges, Floating Sky Islands & 5 Outer Continents.
## Extracted from island.gd to enforce the <= 1,200 LOC module ceiling with zero API change.

const Terrain = preload("res://games/skywake/terrain.gd")


static func build_mega_colliders(w) -> void:
	var r_len: float = w.track.get_baked_length()
	var r_step := 6.0
	var r_cnt := floori(r_len / r_step)
	var r_s := -1
	var r_runs: Array[Vector2i] = []
	for ri in r_cnt:
		var rp: Vector2 = w.track.sample_baked(ri * r_step)
		var ow: bool = not w.in_city(rp) and w.base_height(rp.x, rp.y) < Terrain.SEA + 3.2
		if ow and r_s < 0:
			r_s = ri
		elif not ow and r_s >= 0:
			if ri - r_s >= 4:
				r_runs.append(Vector2i(r_s, ri - 1))
			r_s = -1
	if r_s >= 0 and r_cnt - r_s >= 4:
		r_runs.append(Vector2i(r_s, r_cnt - 1))
	for rrun in r_runs:
		var rmid := (rrun.x + rrun.y) / 2
		var tp: Vector2 = w.track.sample_baked(rmid * r_step)
		var tn: Vector2 = w.track.sample_baked(fposmod(rmid * r_step + 4.0, r_len))
		var tright := (tn - tp).normalized().orthogonal()
		var tdy: float = w.height(tp)
		var th_b := 34.0 if rrun.y - rrun.x >= 12 else 22.0
		for side: float in [-1.0, 1.0]:
			w.solid(tp + tright * (8.2 * side), Vector2(1.5, 1.5), tdy + th_b)
		for ri in range(rrun.x, rrun.y + 1):
			if (ri - rrun.x) % 3 == 0:
				var p_b: Vector2 = w.track.sample_baked(ri * r_step)
				var q_b: Vector2 = w.track.sample_baked(fposmod((ri + 1) * r_step, r_len))
				var dir_b := (q_b - p_b).normalized().orthogonal()
				var y0_b: float = w.height(p_b)
				for side: float in [-1.0, 1.0]:
					w.solid(p_b + dir_b * (7.55 * side), Vector2(1.15, 1.15), y0_b - 0.8)
	var ur_rng := RandomNumberGenerator.new()
	ur_rng.seed = 44711
	var reef: Vector2 = w.REEF_CENTER
	for i in 6:
		var a := TAU * i / 6.
		var rp := reef + Vector2(cos(a) * 26., sin(a) * 26.)
		var rb: Vector3 = w.point(rp)
		if rb.y > Terrain.SEA - 3.2:
			continue
		var tang_a := Vector2(-sin(a), cos(a)) * 2.8
		for s_a: float in [-1.0, 1.0]:
			w.solid(rp + tang_a * s_a, Vector2(0.85, 0.85), rb.y + 5.2)
	for i in 12:
		var a := TAU * i / 12. + 0.25
		var rp := reef + Vector2(cos(a) * ur_rng.randf_range(14., 42.), sin(a) * ur_rng.randf_range(14., 42.))
		var rb: Vector3 = w.point(rp)
		if rb.y > Terrain.SEA - 3.2:
			continue
		var rs := ur_rng.randf_range(2.4, 4.4)
		w.solid(rp, Vector2(rs * 0.75, rs * 0.75), rb.y + rs * 0.55)
	for br in Terrain.CROSS_BRIDGES:
		var a: Vector2 = br.a
		var b: Vector2 = br.b
		var span_v := b - a
		var length := span_v.length()
		var dir := span_v / length
		var right := Vector2(-dir.y, dir.x)
		var ya: float = w.height(a) + 0.14
		var yb: float = w.height(b) + 0.14
		var arch: float = br.arch
		var hw: float = br.hw
		var pylon_ts := [0.28, 0.50, 0.72] if length > 780. else [0.34, 0.66]
		for pt: float in pylon_ts:
			var pp := a.lerp(b, pt)
			var py := lerpf(ya, yb, pt) + sin(pt * PI) * arch
			for cside: float in [-1.0, 1.0]:
				var leg_p := pp + right * (9.0 * cside)
				w.solid(leg_p, Vector2(2.65, 2.65), py + 44.0)
		var post_count := maxi(16, roundi(length / 24.0))
		for i in post_count:
			var t0 := float(i) / float(post_count)
			if i % 2 == 1 and t0 > 0.06 and t0 < 0.94:
				var p0 := a.lerp(b, t0)
				var y0 := lerpf(ya, yb, t0) + sin(t0 * PI) * arch
				for side: float in [-1., 1.]:
					var pier_xz := p0 + right * ((hw - 1.2) * side)
					w.solid(pier_xz, Vector2(1.95, 1.95), y0 - 1.4)
	for isle in Terrain.OUTER_ISLES:
		var ip: Vector2 = isle.pos
		var ir: float = isle.r
		var biome: int = isle.biome
		var lrng := RandomNumberGenerator.new()
		lrng.seed = 99417 + biome * 1009
		if biome == 0:
			if w.map_id == Terrain.MapId.PACIFIC:
				var cp := ip + Vector2(-120., -20.)
				var cp_max: float = w.height(cp)
				if cp_max > Terrain.SEA + 2.:
					w.solid(cp, Vector2(4.7, 3.8), cp_max + 4.8)
		elif biome == 1:
			if w.map_id == Terrain.MapId.PACIFIC:
				for ti in 4:
					var tp := ip + Vector2(-180. + float(ti) * 115., -140.)
					var t_max: float = w.height(tp)
					w.solid(tp, Vector2(14.5, 14.5), t_max + 58. + float(ti % 2) * 28.)
		elif biome == 2:
			for ci in 10:
				var a := float(ci) * TAU / 10.
				var cp := ip + Vector2(cos(a), sin(a)) * lrng.randf_range(120., 360.)
				var csc := lrng.randf_range(1.6, 3.0)
				if w.height(cp) > Terrain.SEA + 18.:
					w.solid(cp, Vector2(4.6 * csc, 4.0 * csc), w.height(cp) + 10.5 * csc)
		elif biome == 3:
			for ai in 7:
				var a := float(ai) * TAU / 7.
				var ap := ip + Vector2(cos(a), sin(a)) * lrng.randf_range(110., 340.)
				if w.height(ap) > Terrain.SEA + 12.:
					var is_arch: bool = (ai % 2 == 0) and w.map_id != Terrain.MapId.FROST
					if not is_arch:
						w.solid(ap, Vector2(6.5, 6.5), w.height(ap) + 14.0)
					else:
						var a_leg := Vector2(cos(a), -sin(a)) * 22.0
						w.solid(ap - a_leg, Vector2(5.2, 5.2), w.height(ap - a_leg) + 14.0)
						w.solid(ap + a_leg, Vector2(5.2, 5.2), w.height(ap + a_leg) + 14.0)
		elif biome == 4:
			var lh_p := ip + Vector2(0., -60.)
			w.solid(lh_p, Vector2(4.8, 4.8), w.height(lh_p) + 34.0)
			if w.map_id == Terrain.MapId.PACIFIC:
				var sc_p := ip + Vector2(-95., 110.)
				w.solid(sc_p, Vector2(4.4, 3.5), w.height(sc_p) + 4.8)
		for ci in 8:
			var ca := float(ci) * TAU / 8. + 0.2
			var cp := ip + Vector2(cos(ca), sin(ca)) * (ir * 0.72)
			var ch_y: float = w.height(cp)
			if ch_y > Terrain.SEA + 8. and w.slope(cp).y < 0.88:
				w.solid(cp, Vector2(6.8, 6.8), ch_y + 11.0)


static func build_mega_world(w) -> void:
	w.mega_root = w.art.node(w)
	w.mega_root.name = "MegaWorld"
	var deck_mat := ShaderMaterial.new()
	deck_mat.shader = preload("res://shaders/bridge_deck.gdshader")
	deck_mat.set_shader_parameter("asphalt_diff", preload("res://assets/terrain/asphalt_diff.jpg"))
	var girder_mat: Material = w.art.paint("3a4a58", 0., "metal")
	for br in Terrain.CROSS_BRIDGES:
		var a: Vector2 = br.a
		var b: Vector2 = br.b
		var span_v := b - a
		var length := span_v.length()
		var dir := span_v / length
		var right := Vector2(-dir.y, dir.x)
		var yaw := atan2(dir.x, dir.y)
		var ya: float = w.height(a) + 0.14
		var yb: float = w.height(b) + 0.14
		var arch: float = br.arch
		var hw: float = br.hw
		var segs := maxi(36, roundi(length / 10.0))
		var verts := PackedVector3Array()
		var norms := PackedVector3Array()
		var uvs := PackedVector2Array()
		var idx := PackedInt32Array()
		var g_verts := PackedVector3Array()
		var g_norms := PackedVector3Array()
		var g_idx := PackedInt32Array()
		for i in segs + 1:
			var t := float(i) / float(segs)
			var p := a.lerp(b, t)
			var y := lerpf(ya, yb, t) + sin(t * PI) * arch
			var lp := p - right * hw
			var rp := p + right * hw
			verts.append(Vector3(lp.x, y, lp.y))
			verts.append(Vector3(rp.x, y, rp.y))
			norms.append(Vector3.UP)
			norms.append(Vector3.UP)
			uvs.append(Vector2(-hw, t * length))
			uvs.append(Vector2(hw, t * length))
			var r3 := Vector3(right.x, 0.0, right.y).normalized()
			g_verts.append(Vector3(lp.x, y - 1.85, lp.y)); g_norms.append(Vector3.DOWN)
			g_verts.append(Vector3(rp.x, y - 1.85, rp.y)); g_norms.append(Vector3.DOWN)
			g_verts.append(Vector3(lp.x, y - 1.85, lp.y)); g_norms.append(-r3)
			g_verts.append(Vector3(lp.x, y, lp.y)); g_norms.append(-r3)
			g_verts.append(Vector3(rp.x, y - 1.85, rp.y)); g_norms.append(r3)
			g_verts.append(Vector3(rp.x, y, rp.y)); g_norms.append(r3)
			if i > 0:
				var k := i * 2
				idx.append_array([k - 2, k, k - 1, k - 1, k, k + 1])
				var gk := i * 6
				var gp := gk - 6
				g_idx.append_array([gp, gp + 1, gk, gp + 1, gk + 1, gk])
				g_idx.append_array([gp + 2, gk + 2, gp + 3, gk + 2, gk + 3, gp + 3])
				g_idx.append_array([gp + 4, gp + 5, gk + 4, gp + 5, gk + 5, gk + 4])
		var d_mi: MeshInstance3D = w.art.mesh_node(w.mega_root, w.art.array_mesh(verts, idx, norms, uvs), deck_mat)
		d_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var g_mi: MeshInstance3D = w.art.mesh_node(w.mega_root, w.art.array_mesh(g_verts, g_idx, g_norms), girder_mat)
		g_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var pylon_ts := [0.28, 0.50, 0.72] if length > 780. else [0.34, 0.66]
		for pt: float in pylon_ts:
			var pp := a.lerp(b, pt)
			var py := lerpf(ya, yb, pt) + sin(pt * PI) * arch
			var tower_h := 44.0
			w.art.stamp_glb("bridge_pylon", Vector3(pp.x, py, pp.y), Vector3(1.12, tower_h / 34.0, 1.12), Vector3(0., yaw, 0.), 2600., false)
			for cside: float in [-1.0, 1.0]:
				var leg_p := pp + right * (9.0 * cside)
				var caisson_bot: float = minf(Terrain.SEA - 14.0, w.height(leg_p) - 2.5)
				w.art.beam("hex", Vector3(leg_p.x, caisson_bot, leg_p.y), Vector3(leg_p.x, py - 14.0, leg_p.y), 2.55, "5c6874")
			for side: float in [-1., 1.]:
				for ci in range(-5, 6):
					if ci == 0:
						continue
					var ct := clampf(pt + float(ci) * (24.0 / length), 0.04, 0.96)
					var cp := a.lerp(b, ct) + right * (hw * 0.96 * side)
					var cy := lerpf(ya, yb, ct) + sin(ct * PI) * arch + 0.9
					var anchor := Vector3((pp + right * (8.8 * side)).x, py + tower_h - 3.0 - absf(float(ci)) * 2.2, (pp + right * (8.8 * side)).y)
					w.art.beam("tube", Vector3(cp.x, cy, cp.y), anchor, 0.14, "dfe8f0")
					w.art.stamp("box", Vector3(cp.x, cy - 0.12, cp.y), Vector3(0.42, 0.36, 0.56), "3c4a58", Vector3(0., yaw, 0.))
		var post_count := maxi(16, roundi(length / 24.0))
		for i in post_count:
			var t0 := float(i) / float(post_count)
			var t1 := float(i + 1) / float(post_count)
			var p0 := a.lerp(b, t0)
			var p1 := a.lerp(b, t1)
			var y0 := lerpf(ya, yb, t0) + sin(t0 * PI) * arch
			var y1 := lerpf(ya, yb, t1) + sin(t1 * PI) * arch
			for side: float in [-1., 1.]:
				var s0 := Vector3((p0 + right * (hw + 0.12) * side).x, y0, (p0 + right * (hw + 0.12) * side).y)
				var s1 := Vector3((p1 + right * (hw + 0.12) * side).x, y1, (p1 + right * (hw + 0.12) * side).y)
				w.art.beam("box", s0 + Vector3.UP * 0.92, s1 + Vector3.UP * 0.92, 0.36, "dce2e8")
				if i % 2 == 1 and t0 > 0.06 and t0 < 0.94:
					var pier_xz := p0 + right * ((hw - 1.2) * side)
					var pfoot_y: float = minf(Terrain.SEA - 12.0, w.height(pier_xz) - 2.5)
					w.art.beam("hex", Vector3(pier_xz.x, pfoot_y, pier_xz.y), Vector3(pier_xz.x, y0 - 1.65, pier_xz.y), 1.85, "63707c")
					var ltop := s0 + Vector3.UP * 5.6
					w.art.stamp("box", s0 + Vector3.UP * 0.96, Vector3(0.46, 0.24, 0.46), "3a4a58", Vector3(0., yaw, 0.))
					w.art.beam("tube", s0 + Vector3.UP * 0.96, ltop, 0.16, "4a5b6c")
					w.art.stamp("orb", ltop, Vector3(0.48, 0.34, 0.48), "ffe6a6", Vector3.ZERO, "", 2.4)

	var sky_top_mat := StandardMaterial3D.new()
	sky_top_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	sky_top_mat.roughness = 0.86
	if w.map_id == Terrain.MapId.DESERT:
		sky_top_mat.albedo_texture = preload("res://assets/terrain/sand_diff.jpg")
		sky_top_mat.albedo_color = Color("d8aa6a")
	elif w.map_id == Terrain.MapId.FROST:
		sky_top_mat.albedo_texture = preload("res://assets/terrain/snow_diff.jpg")
		sky_top_mat.albedo_color = Color("e8f4fc")
	else:
		sky_top_mat.albedo_texture = preload("res://assets/terrain/grass_diff.jpg")
		sky_top_mat.albedo_color = Color("469842")
	var sky_rock_mat := ShaderMaterial.new()
	sky_rock_mat.shader = preload("res://shaders/sky_rock.gdshader")
	sky_rock_mat.set_shader_parameter("cliff_diff", preload("res://assets/terrain/cliff_diff.jpg"))
	sky_rock_mat.set_shader_parameter("map_id", w.map_id)
	w.sky_updraft_mat = ShaderMaterial.new()
	w.sky_updraft_mat.shader = preload("res://shaders/sky_updraft.gdshader")
	w.sky_updraft_mat.set_shader_parameter("day", w.light_level)
	w.sky_updraft_mat.set_shader_parameter("map_id", w.map_id)
	var updraft_mat: ShaderMaterial = w.sky_updraft_mat
	w.sky_falls_mat = ShaderMaterial.new()
	w.sky_falls_mat.shader = preload("res://shaders/falls.gdshader")
	w.sky_falls_mat.set_shader_parameter("day", w.light_level)
	w.sky_falls_mat.set_shader_parameter("dusk", w.twilight)
	var crystal_mesh: Mesh = w.art.load_glb_mesh("wind_crystal", preload("res://assets/props/wind_crystal.glb"), false)
	w.sky_relics.clear()
	for idx_s in Terrain.SKY_ISLANDS.size():
		var sk: Dictionary = Terrain.SKY_ISLANDS[idx_s]
		var sp: Vector2 = sk.pos
		var sy: float = sk.y
		var sr: float = sk.r
		var snode: Node3D = w.art.node(w.mega_root, Vector3(sp.x, sy, sp.y))
		var top_mi: MeshInstance3D = w.art.mesh_node(snode, make_sky_disc(w.art, sr, 28), sky_top_mat)
		top_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var bot_mi: MeshInstance3D = w.art.mesh_node(snode, make_sky_cone(w.art, sr, sr * 1.24, 28), sky_rock_mat)
		bot_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var core_hex := "ffbe48" if w.map_id == Terrain.MapId.DESERT else "4ef2ff"
		w.art.stamp("gem", Vector3(sp.x, sy - sr * 1.18, sp.y), Vector3(6.2, 16.5, 6.2), core_hex, Vector3.ZERO, "", 3.6)
		w.art.stamp("ring", Vector3(sp.x, sy - sr * 0.88, sp.y), Vector3(sr * 0.72, 1.2, sr * 0.72), core_hex, Vector3(0.12, float(idx_s), -0.08), "", 2.4)
		for fi in 7:
			var fa := float(fi) * TAU / 7.0 + float(idx_s) * 0.7
			var fr := sr * (1.28 + 0.16 * sin(float(fi) * 2.3))
			var fy := sy - sr * (0.28 + 0.32 * float(fi % 3) * 0.5)
			var rk_sat := "boulder" if (fi % 2 == 0 or w.map_id != Terrain.MapId.PACIFIC) else "rock_moss"
			w.art.stamp_glb(rk_sat, Vector3(sp.x + cos(fa) * fr, fy, sp.y + sin(fa) * fr), Vector3.ONE * (3.2 + float(fi % 3) * 1.4), Vector3(0.28 * sin(fa), fa, 0.22 * cos(fa)), 1550., false)
			if w.map_id == Terrain.MapId.PACIFIC and fi % 2 == 0:
				var vx := sp.x + cos(fa + 0.3) * (sr * 0.96)
				var vz := sp.y + sin(fa + 0.3) * (sr * 0.96)
				var vlen := 14.0 + float(fi % 3) * 7.5
				w.art.stamp("tube", Vector3(vx, sy - vlen * 0.5 - 0.5, vz), Vector3(0.55, vlen, 0.55), "2f7d42", Vector3(0.06 * sin(fa), 0., 0.06 * cos(fa)))
		var sky_yaw := float(idx_s) * 1.25
		w.art.stamp_glb("research_gate", Vector3(sp.x, sy - 0.35, sp.y - sr * 0.42), Vector3.ONE * 0.92, Vector3(0., sky_yaw, 0.), 1450., false)
		var tree_key := "palm_lod" if w.map_id == Terrain.MapId.DESERT else ("snow_pine" if w.map_id == Terrain.MapId.FROST else ("blossom" if idx_s == 0 else "tree_lod"))
		for ti in 6:
			var ta := float(ti) * TAU / 6.0 + float(idx_s) * 0.4
			var tr := sr * (0.58 if ti % 2 == 0 else 0.74)
			var tp := Vector3(sp.x + cos(ta) * tr, sy - 0.25, sp.y + sin(ta) * tr)
			var t_sc := 11.5 + float(ti % 3) * 2.2
			w.art.stamp_glb(tree_key, tp, Vector3.ONE * t_sc, Vector3(0., ta, 0.), 1650., false)
			w._register_tree(tp, tp.y + clampf(t_sc * 0.56, 5.0, 9.0), 0.50, 0)
			if ti % 2 == 0:
				w.art.stamp_glb("rock_moss" if w.map_id == Terrain.MapId.PACIFIC else "boulder", tp + Vector3(cos(ta + 0.5) * 4.2, -0.25, sin(ta + 0.5) * 4.2), Vector3.ONE * 2.4, Vector3(0., ta, 0.), 750., false)
		if w.map_id == Terrain.MapId.PACIFIC:
			var wf_dir := Vector2.from_angle(sky_yaw + 0.8)
			var wf_p := sp + wf_dir * (sr * 0.92)
			var wf_mi: MeshInstance3D = w.art.mesh_node(w.mega_root, w.art.make_waterfall_mesh(11.0, 96.0, 14.0), w.sky_falls_mat, Vector3(wf_p.x, sy - 0.2, wf_p.y))
			wf_mi.rotation.y = atan2(wf_dir.x, wf_dir.y)
			wf_mi.visibility_range_end = 1550.
			wf_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var up: Vector2 = sk.updraft
		var up_bot: float = maxf(Terrain.SEA, w.height(up))
		var up_h := (sy + 26.0) - up_bot
		var beam: MeshInstance3D = w.art.mesh_node(w.mega_root, w.art.shapes.tube, updraft_mat, Vector3(up.x, up_bot + up_h * 0.5, up.y))
		beam.scale = Vector3(11.5, up_h, 11.5)
		beam.visibility_range_end = 1350.
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		w.art.stamp("hex", Vector3(sp.x, sy + 0.22, sp.y), Vector3(7.6, 0.44, 7.6), "cfd6dc")
		w.art.stamp("ring", Vector3(sp.x, sy + 0.48, sp.y), Vector3(6.8, 0.18, 6.8), core_hex, Vector3.ZERO, "", 2.8)
		for ri in 4:
			var ra := float(ri) * PI * 0.5 + sky_yaw
			w.art.stamp("gem", Vector3(sp.x + cos(ra) * 4.4, sy + 1.35, sp.y + sin(ra) * 4.4), Vector3(0.55, 2.2, 0.55), core_hex, Vector3.ZERO, "", 3.2)
		var relic: Node3D = w.art.node(w.mega_root, Vector3(sp.x, sy + 2.6, sp.y))
		var rmi := MeshInstance3D.new()
		rmi.mesh = crystal_mesh
		rmi.scale = Vector3.ONE * 2.2
		rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		relic.add_child(rmi)
		w.sky_relics.append({"node": relic, "pos": Vector3(sp.x, sy + 2.6, sp.y), "name": sk.name, "collected": false})

	w._emerald_pier_info = {}
	var out_rng := RandomNumberGenerator.new()
	out_rng.seed = 99417
	for isle in Terrain.OUTER_ISLES:
		var ip: Vector2 = isle.pos
		var ir: float = isle.r
		var biome: int = isle.biome
		var lrng := RandomNumberGenerator.new()
		lrng.seed = 99417 + biome * 1009
		if biome == 0:
			if w.map_id == Terrain.MapId.PACIFIC:
				var pdir := Vector2(-0.98, 0.18).normalized()
				var pp := ip + pdir * (ir * 0.78)
				for step_i in range(40, 115):
					var test_p := ip + pdir * (ir * (float(step_i) / 100.0))
					if w.height(test_p) <= Terrain.SEA + 0.5:
						pp = test_p - pdir * 4.0
						break
				var cp := pp - pdir * 28.0 + Vector2(0.0, 62.0)
				var best_flat := 999.0
				for ang_i in 32:
					var ta := float(ang_i) * TAU / 32.0
					for rad_c: float in [20.0, 40.0, 65.0, 95.0]:
						var cand_c := pp - pdir * 34.0 + Vector2(0.0, 62.0) + Vector2(cos(ta), sin(ta)) * rad_c
						if cand_c.distance_to(Terrain.CROSS_BRIDGES[0].b) < 48.0 or w.road_distance(cand_c) < 18.0:
							continue
						var ch0: float = w.height(cand_c)
						if ch0 < Terrain.SEA + 3.2 or ch0 > Terrain.SEA + 24.0:
							continue
						var c_hi := ch0
						var c_lo := ch0
						for ox_c: float in [-5.0, 5.0]:
							for oz_c: float in [-4.0, 4.0]:
								var ch_e: float = w.height(cand_c + Vector2(ox_c, oz_c))
								c_hi = maxf(c_hi, ch_e)
								c_lo = minf(c_lo, ch_e)
						if (c_hi - c_lo) < best_flat:
							best_flat = c_hi - c_lo
							cp = cand_c
				var cp_max: float = w.height(cp)
				var cp_min := cp_max
				for cx_o: float in [-4.5, 4.5]:
					for cz_o: float in [-3.5, 3.5]:
						var ch_c: float = w.height(cp + Vector2(cx_o, cz_o))
						cp_max = maxf(cp_max, ch_c)
						cp_min = minf(cp_min, ch_c)
				if cp_max > Terrain.SEA + 2.:
					var plinth_h := clampf(cp_max - cp_min + 1.8, 1.8, 4.8)
					w.art.stamp("box", Vector3(cp.x, cp_max - plinth_h * 0.5, cp.y), Vector3(9.4, plinth_h, 7.6), "485664", Vector3(0., 0.8, 0.))
					w.art.stamp_glb("coastal_cafe", Vector3(cp.x, cp_max - 0.06, cp.y), Vector3.ONE * 1.15, Vector3(0., 0.8, 0.), 780., false)
				var pyaw := atan2(-pdir.x, -pdir.y)
				w.art.stamp_glb("harbor_pier", Vector3(pp.x, Terrain.SEA + 1.32, pp.y), Vector3.ONE * 1.15, Vector3(0., pyaw, 0.), 950., false)
				w._emerald_pier_info = {"p": pp, "dir": pdir, "yaw": pyaw, "deck_y": Terrain.SEA + 1.38, "cafe": cp}
		elif biome == 1:
			if w.map_id == Terrain.MapId.PACIFIC:
				for ti in 4:
					var tp := ip + Vector2(-180. + float(ti) * 115., -140.)
					var t_max: float = w.height(tp)
					var t_min := t_max
					for tx_o: float in [-14., 14.]:
						for tz_o: float in [-14., 14.]:
							var th_c: float = w.height(tp + Vector2(tx_o, tz_o))
							t_max = maxf(t_max, th_c)
							t_min = minf(t_min, th_c)
					var pod_h := maxf(4.0, (t_max - t_min) + 3.0)
					w.art.stamp("box", Vector3(tp.x, t_max - pod_h * 0.5, tp.y), Vector3(29.5, pod_h, 29.5), "2f3d4c")
					var ak: String = ["arcology_a", "arcology_b", "arcology_c"][ti % 3]
					w.art.stamp_glb(ak, Vector3(tp.x, t_max - 0.15, tp.y), Vector3(28., 58. + float(ti % 2) * 28., 28.), Vector3(0., float(ti) * PI * 0.5, 0.), 2600., false)
				for ri in 14:
					var rx := ip.x - 240. + float(ri) * 38.
					for side: float in [-1., 1.]:
						var rp := Vector2(rx, ip.y + side * 24.)
						var rh: float = w.height(rp)
						if rh > Terrain.SEA + 4.:
							w.art.stamp_glb("plaza_bollard", Vector3(rp.x, rh - 0.05, rp.y), Vector3.ONE * 1.45, Vector3.ZERO, 950., false)
							w.art.stamp("orb", Vector3(rp.x, rh + 1.65, rp.y), Vector3(0.42, 0.42, 0.42), "56f6ff" if ri % 2 == 0 else "ffd86b", Vector3.ZERO, "", 3.0)
			w.art.stamp_glb("orbital_ring", w.point(ip, 155.), Vector3.ONE * 0.85, Vector3(0.22, 0.65, -0.06), 5400., false)
		elif biome == 2:
			for ci in 10:
				var a := float(ci) * TAU / 10.
				var cp := ip + Vector2(cos(a), sin(a)) * lrng.randf_range(120., 360.)
				var csc := lrng.randf_range(1.6, 3.0)
				if w.height(cp) > Terrain.SEA + 18.:
					var c_min: float = minf(w.height(cp), minf(w.height(cp + Vector2(6., 0.)), w.height(cp - Vector2(6., 0.))))
					var rock_k := "fort_ruin" if w.map_id == Terrain.MapId.DESERT else "snow_crag"
					w.art.stamp_glb(rock_k, Vector3(cp.x, c_min - 1.2, cp.y), Vector3.ONE * csc, Vector3(0., a, 0.), 3600., false)
		elif biome == 3:
			for ai in 7:
				var a := float(ai) * TAU / 7.
				var ap := ip + Vector2(cos(a), sin(a)) * lrng.randf_range(110., 340.)
				if w.height(ap) > Terrain.SEA + 12.:
					var is_arch: bool = (ai % 2 == 0) and w.map_id != Terrain.MapId.FROST
					var a_right := Vector2(cos(a), -sin(a)) * 24.0
					var base_y: float = minf(w.height(ap), minf(w.height(ap + a_right), w.height(ap - a_right))) if is_arch else w.height(ap)
					var rk := "mesa_arch" if is_arch else ("snow_crag" if w.map_id == Terrain.MapId.FROST else "fort_ruin")
					w.art.stamp_glb(rk, Vector3(ap.x, base_y - (2.4 if is_arch else 1.2), ap.y), Vector3.ONE * (1.35 if is_arch else 1.8), Vector3(0., a, 0.), 3600., false)
		elif biome == 4:
			var lh_p := ip + Vector2(0., -60.)
			w.art.stamp_glb("relay_turbine", w.point(lh_p, -0.2), Vector3.ONE * 1.45, Vector3.ZERO, 3800., false)
			w.art.stamp_glb("beacon_core", w.point(lh_p, 35.8), Vector3.ONE * 1.35, Vector3.ZERO, 2800., false)
			if w.map_id == Terrain.MapId.PACIFIC:
				var sc_p := ip + Vector2(-95., 110.)
				var sc_max: float = w.height(sc_p)
				var sc_min := sc_max
				for cx_o: float in [-4., 4.]:
					for cz_o: float in [-3.5, 3.5]:
						var sh_c: float = w.height(sc_p + Vector2(cx_o, cz_o))
						sc_max = maxf(sc_max, sh_c)
						sc_min = minf(sc_min, sh_c)
				var sp_h := maxf(2.0, sc_max - sc_min + 2.0)
				w.art.stamp("box", Vector3(sc_p.x, sc_max - sp_h * 0.5, sc_p.y), Vector3(8.8, sp_h, 7.0), "485664", Vector3(0., 2.2, 0.))
				w.art.stamp_glb("coastal_cafe", Vector3(sc_p.x, sc_max - 0.06, sc_p.y), Vector3.ONE * 1.05, Vector3(0., 2.2, 0.), 780., false)
		for k in 260:
			var ang := out_rng.randf() * TAU
			var rad := sqrt(out_rng.randf()) * (ir * 0.88)
			var tp := ip + Vector2(cos(ang), sin(ang)) * rad
			var th_y: float = w.height(tp)
			if th_y < Terrain.SEA + 2.2 or w.slope(tp).y < 0.64:
				continue
			if biome == 1 and absf(tp.x - ip.x) < 270. and absf(tp.y - ip.y) < 42.:
				continue
			var sc := out_rng.randf_range(12.5, 24.0)
			var key := "tree_lod"
			if w.map_id == Terrain.MapId.DESERT:
				key = "palm_lod" if th_y < Terrain.SEA + 14. else "dry_tree"
			elif w.map_id == Terrain.MapId.FROST:
				key = "snow_pine"
			else:
				if biome == 0:
					key = "palm_lod" if (th_y < Terrain.SEA + 20. or k % 3 == 0) else "tree_lod"
				elif biome == 1:
					key = "tree_c_lod" if k % 2 == 0 else "palm_lod"
				elif biome == 2:
					key = "snow_pine"
				elif biome == 3:
					key = "dry_tree"
				elif biome == 4:
					key = "blossom" if k < 42 else "tree_lod"
			var sc_mul := 0.68 if key == "dry_tree" else 1.15
			var bury_y: float = w._tree_bury(tp, sc * sc_mul, 0.50)
			w.art.stamp_glb(key, Vector3(tp.x, th_y - bury_y, tp.y), Vector3.ONE * (sc * sc_mul), Vector3(0., out_rng.randf() * TAU, 0.), 1550., false)
			var ot_kind := 4 if ("palm" in key or "dry" in key) else (3 if "snow" in key else 0)
			w._register_tree(Vector3(tp.x, th_y, tp.y), th_y + clampf(sc * sc_mul * 0.50, 5.0, 11.5), clampf(sc * sc_mul * 0.032, 0.44, 0.78), ot_kind)
		for ci in 8:
			var ca := float(ci) * TAU / 8. + 0.2
			var cp := ip + Vector2(cos(ca), sin(ca)) * (ir * 0.72)
			var ch_y: float = w.height(cp)
			if ch_y > Terrain.SEA + 8. and w.slope(cp).y < 0.88:
				w.art.stamp_glb("rock_face", Vector3(cp.x, ch_y - 6.0, cp.y), Vector3(14., 15., 14.), Vector3(0., ca, 0.), 1650., false)


static func make_sky_disc(art, r: float, segs: int) -> ArrayMesh:
	var verts := PackedVector3Array([Vector3.ZERO])
	var norms := PackedVector3Array([Vector3.UP])
	var uvs := PackedVector2Array([Vector2(0.5, 0.5)])
	var idx := PackedInt32Array()
	for i in segs:
		var a := TAU * float(i) / float(segs)
		verts.append(Vector3(cos(a) * r, 0.0, sin(a) * r))
		norms.append(Vector3.UP)
		uvs.append(Vector2(0.5 + cos(a) * r * 0.14, 0.5 + sin(a) * r * 0.14))
		idx.append_array([0, 1 + i, 1 + (i + 1) % segs])
	return art.array_mesh(verts, idx, norms, uvs)


static func make_sky_cone(art, r: float, depth: float, segs: int) -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var idx := PackedInt32Array()
	var rings := [
		[r * 1.01, 0.0],
		[r * 0.96, -depth * 0.11],
		[r * 0.88, -depth * 0.24],
		[r * 0.74, -depth * 0.42],
		[r * 0.52, -depth * 0.62],
		[r * 0.32, -depth * 0.78],
		[r * 0.15, -depth * 0.91],
	]
	for ri in rings.size():
		var rr: float = rings[ri][0]
		var ry: float = rings[ri][1]
		for i in segs:
			var a := TAU * float(i) / float(segs)
			var shelf := 1.0 + 0.18 * sin(a * 5.0 + float(ri) * 1.35) + 0.12 * cos(a * 9.0 - float(ri) * 0.9) + 0.06 * sin(a * 13.0)
			var cr := rr * (1.0 if ri == 0 else shelf)
			var cy := ry + (0.0 if ri == 0 else (2.4 * sin(a * 4.0 + float(ri) * 2.1)))
			verts.append(Vector3(cos(a) * cr, cy, sin(a) * cr))
			norms.append(Vector3(cos(a), -0.38 - float(ri) * 0.06, sin(a)).normalized())
			if ri > 0:
				var p0 := (ri - 1) * segs + i
				var p1 := (ri - 1) * segs + (i + 1) % segs
				var c0 := ri * segs + i
				var c1 := ri * segs + (i + 1) % segs
				idx.append_array([p0, c0, p1, p1, c0, c1])
	var tip := verts.size()
	verts.append(Vector3(0.0, -depth, 0.0))
	norms.append(Vector3.DOWN)
	var last_r := (rings.size() - 1) * segs
	for i in segs:
		idx.append_array([last_r + i, tip, last_r + (i + 1) % segs])
	return art.array_mesh(verts, idx, norms)


static func build_bridges_and_rails(w) -> void:
	var art = w.art
	var track: Curve2D = w.track
	var length: float = track.get_baked_length()
	var step := 6.0
	var count := floori(length / step)
	var span_start := -1
	var bridge_runs: Array[Vector2i] = []
	for i in count:
		var p := track.sample_baked(i * step)
		var over_water: bool = not w.in_city(p) and w.base_height(p.x, p.y) < Terrain.SEA + 3.2
		if over_water and span_start < 0:
			span_start = i
		elif not over_water and span_start >= 0:
			if i - span_start >= 4:
				bridge_runs.append(Vector2i(span_start, i - 1))
			span_start = -1
	if span_start >= 0 and count - span_start >= 4:
		bridge_runs.append(Vector2i(span_start, count - 1))
	for run in bridge_runs:
		var mid := (run.x + run.y) / 2
		var tower_p := track.sample_baked(mid * step)
		var tower_next := track.sample_baked(fposmod(mid * step + 4., length))
		var tower_fwd := (tower_next - tower_p).normalized()
		var tower_right := tower_fwd.orthogonal()
		var tower_yaw := atan2(tower_fwd.x, tower_fwd.y)
		var deck_y: float = w.height(tower_p)
		var tower_h := 34. if run.y - run.x >= 12 else 22.
		art.stamp_glb("bridge_pylon", Vector3(tower_p.x, deck_y, tower_p.y), Vector3(1.0, tower_h / 34.0, 1.0), Vector3(0., tower_yaw, 0.), 2800., false)
		for i in range(run.x, run.y + 1):
			var p := track.sample_baked(i * step)
			var q := track.sample_baked(fposmod((i + 1) * step, length))
			var dir := (q - p).normalized().orthogonal()
			var y0: float = w.height(p)
			var y1: float = w.height(q)
			for side: float in [-1., 1.]:
				var a := Vector3((p + dir * 7.55 * side).x, y0, (p + dir * 7.55 * side).y)
				var b := Vector3((q + dir * 7.55 * side).x, y1, (q + dir * 7.55 * side).y)
				art.beam("box", a + Vector3.UP * .82, b + Vector3.UP * .82, .34, "e2ded4")
				art.beam("box", a - Vector3.UP * .55, b - Vector3.UP * .55, .95, "8f99a3")
				if (i - run.x) % 2 == 0:
					art.stamp("box", a + Vector3.UP * .42, Vector3(.26, 1.1, .26), "5f6f7e")
				if (i - run.x) % 3 == 0:
					var pier_top := a - Vector3.UP * .8
					var pier_bot := Vector3(a.x, Terrain.SEA - 10., a.z)
					art.beam("hex", pier_bot, pier_top, 1.35, "69747e")
				if (i - run.x) % 4 == 0:
					var lamp_top := a + Vector3.UP * 4.8
					art.beam("tube", a + Vector3.UP * .6, lamp_top, .14, "4d5d6e")
					art.stamp("orb", lamp_top, Vector3(.42, .3, .42), "ffe4a0", Vector3.ZERO, "", 2.1)
				var delta_i := absi(i - mid)
				if delta_i >= 2 and delta_i <= 11 and delta_i % 2 == 0:
					var anchor := Vector3((tower_p + tower_right * 8.2 * side).x, deck_y + tower_h - 2.5 - float(delta_i) * .75, (tower_p + tower_right * 8.2 * side).y)
					art.beam("tube", a + Vector3.UP * .9, anchor, .12, "d8e1e8")
	for i in range(0, count, 2):
		var p := track.sample_baked(i * step)
		if w.in_city(p) or w.base_height(p.x, p.y) < Terrain.SEA + 3.2 or p.distance_to(w.START) < 42.:
			continue
		var q := track.sample_baked(fposmod((i + 2) * step, length))
		if w.in_city(q) or w.base_height(q.x, q.y) < Terrain.SEA + 3.2 or q.distance_to(w.START) < 42.:
			continue
		var dir := (q - p).normalized().orthogonal()
		var y0: float = w.height(p)
		var y1: float = w.height(q)
		for side: float in [-1., 1.]:
			var a := Vector3((p + dir * 7.75 * side).x, y0, (p + dir * 7.75 * side).y)
			var b := Vector3((q + dir * 7.75 * side).x, y1, (q + dir * 7.75 * side).y)
			art.stamp("box", a + Vector3.UP * .38, Vector3(.16, .84, .16), "4a5866")
			art.beam("box", a + Vector3.UP * .64, b + Vector3.UP * .64, .17, "b6c2cc")
			if i % 12 == 0:
				art.stamp("box", a + Vector3.UP * .82, Vector3(.08, .10, .14), "ffba48", Vector3.ZERO, "", 1.85)
