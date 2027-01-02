extends RefCounted
## Layer 3 Skywake Mirror City Arcology Town, Traffic Signals & City Traffic Builder.
## Extracted from island.gd to enforce the <= 1,200 LOC module ceiling with zero API change.

const Terrain = preload("res://games/skywake/terrain.gd")
const TRAFFIC_GANTRY_SCENE = preload("res://assets/props/traffic_gantry_pro.glb")


static func _make_sig_mat(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.16
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 0.2
	return m


static func build_town(w, visuals: bool) -> void:
	if w.map_id != Terrain.MapId.PACIFIC:
		return
	var paint := ["e6eaee", "d94a1c", "1a98a8", "f0c24b", "283c54", "e87654", "52c49c"]
	var arco_styles := [
		{"key": "arco_ivory", "mh": 1.0500, "roof_frac": 0.94, "podium": "e4e8ec", "trim": "3a5268", "neon": "48f0ff"},
		{"key": "arco_terra", "mh": 1.0125, "roof_frac": 0.98, "podium": "c9825e", "trim": "4a3428", "neon": "ff8a52"},
		{"key": "arco_obsidian", "mh": 1.0300, "roof_frac": 0.88, "podium": "202c3c", "trim": "5c7288", "neon": "52f6ff"},
		{"key": "arco_emerald", "mh": 1.0125, "roof_frac": 0.98, "podium": "8cb0a0", "trim": "2f4f48", "neon": "5efcb8"},
		{"key": "arco_gold", "mh": 1.0500, "roof_frac": 0.94, "podium": "cfc4ae", "trim": "8c6e3a", "neon": "ffd662"},
		{"key": "arco_coral", "mh": 1.0300, "roof_frac": 0.88, "podium": "dfc4b4", "trim": "2a4460", "neon": "ff9870"},
	]
	var built_towers := {}
	for row in range(-2, 3):
		for col in range(-2, 3):
			var center: Vector2 = Terrain.CITY + Vector2(col, row) * 110.
			for sx in [-1, 1]:
				for sz in [-1, 1]:
					var p := center + Vector2(sx, sz) * 30.
					if p.distance_to(Terrain.CITY + Vector2(80., -80.)) < 20.:
						w.solid(Terrain.CITY + Vector2(80., -80.), Vector2.ONE * 13.6, 298.)
						continue
					if p.distance_to(Terrain.CITY) < 64. or w.rng.randf() < .18:
						var is_auto_lot: bool = (row == 1 and col == 0 and sx == 1 and sz == -1)
						if not is_auto_lot and p.distance_to(Terrain.CITY) < 64.:
							var planter_col_p := p + Vector2(-sx * 10.0, -sz * 10.0)
							w.solid(planter_col_p, Vector2(2.15, 2.15), w.point(planter_col_p).y + 0.72)
						if visuals and not is_auto_lot:
							if p.distance_to(Terrain.CITY) < 64.:
								w.art.stamp("box", w.point(p, .08), Vector3(33.4, .16, 33.4), "7c8894")
								w.art.stamp("box", w.point(p, .13), Vector3(30.6, .12, 30.6), "b8b5ab")
								w.art.stamp("box", w.point(p, .19), Vector3(25.4, .03, .28), "4eece4", Vector3.ZERO, "", 1.15)
								w.art.stamp("box", w.point(p, .19), Vector3(.28, .03, 25.4), "4eece4", Vector3.ZERO, "", 1.15)
								var planter_p := p + Vector2(-sx * 10.0, -sz * 10.0)
								w.art.stamp("box", w.point(planter_p, .34), Vector3(4.3, .54, 4.3), "8a949e")
								w.art.stamp("box", w.point(planter_p, .42), Vector3(3.5, .44, 3.5), "2f261f")
								w.art.stamp_glb("fern", w.point(planter_p, .56), Vector3(0.42, 0.72, 0.42), Vector3(0., float(col + row), 0.), 320., false)
								w.art.stamp_glb("shrub_a", w.point(planter_p + Vector2(sx * 0.35, -sz * 0.35), .56), Vector3(0.32, 0.72, 0.90), Vector3(0., float(col - row) + 0.8, 0.), 280., false)
								var bx_p := p + Vector2(-sx * 3.8, -sz * 13.2)
								w.plaza_benches.append(w.point(bx_p, .52))
								w.art.stamp_glb("plaza_bench", w.point(bx_p, .19), Vector3.ONE, Vector3(0., 0. if sz > 0 else PI, 0.), 260., false)
								var bz_p := p + Vector2(-sx * 13.2, -sz * 3.8)
								w.plaza_benches.append(w.point(bz_p, .52))
								w.art.stamp_glb("plaza_bench", w.point(bz_p, .19), Vector3.ONE, Vector3(0., PI * 0.5 if sx > 0 else -PI * 0.5, 0.), 260., false)
								for bx_i in [-1, 1]:
									for bz_i in [-1, 1]:
										var bp := p + Vector2(float(bx_i) * 14.4, float(bz_i) * 14.4)
										w.art.stamp_glb("plaza_bollard", w.point(bp, .19), Vector3.ONE, Vector3.ZERO, 240., false)
							else:
								w.art.stamp("box", w.point(p, .05), Vector3(32.4, .10, 32.4), "c4beb0")
								w.art.stamp("box", w.point(p, .14), Vector3(31.0, .12, 31.0), "38683e")
								w.art.stamp("box", w.point(p, .22), Vector3(28.0, .06, 2.8), "a6784e")
								w.art.stamp("box", w.point(p, .22), Vector3(2.8, .06, 28.0), "a6784e")
								w.art.stamp_glb("fern", w.point(p, .25), Vector3(1.3, 1.05, 1.3), Vector3(0., float(col + row), 0.), 340., false)
						for i in 4:
							var th: float = w.rng.randf_range(8.5, 14.)
							if not is_auto_lot:
								w.tree(p + Vector2.from_angle(i * 1.57) * 11., th, false)
						if is_auto_lot and visuals:
							w.art.stamp("box", w.point(p, .04), Vector3(31.0, .10, 31.0), "262f3a")
							w.art.stamp("box", w.point(p + Vector2(-12.0, 0.0), .06), Vector3(14.0, .08, 11.0), "232c36")
							w.art.stamp("box", w.point(p + Vector2(-11.0, -4.4), .12), Vector3(10.0, .03, .22), "52f4ff", Vector3.ZERO, "", 1.5)
							w.art.stamp("box", w.point(p + Vector2(-11.0, 4.4), .12), Vector3(10.0, .03, .22), "52f4ff", Vector3.ZERO, "", 1.5)
						continue
					var h: float = w.rng.randf_range(26., 96.) * (1.82 - p.distance_to(Terrain.CITY) * .0024)
					var bw: float = w.rng.randf_range(22., 35.)
					var bl: float = w.rng.randf_range(24., 35.)
					var b: Vector3 = w.point(p)
					w.rng.randi()
					var is_south_lot: bool = (row == 1 and col == 0 and sz == -1 and (sx == 1 or sx == -1))
					var is_safe_lot: bool = (row == -1 and col == 0 and sz == 1 and sx == 1)
					if is_south_lot or is_safe_lot:
						if visuals:
							w.art.stamp("box", w.point(p, .06), Vector3(31.0, .14, 31.0), "2b3440")
							if is_south_lot and sx == 1:
								w.art.stamp("box", w.point(p + Vector2(-12.0, 0.0), .09), Vector3(14.0, .10, 11.0), "262f3a")
								w.art.stamp("box", w.point(p + Vector2(-11.0, -4.4), .15), Vector3(10.0, .03, .22), "52f4ff", Vector3.ZERO, "", 1.5)
								w.art.stamp("box", w.point(p + Vector2(-11.0, 4.4), .15), Vector3(10.0, .03, .22), "52f4ff", Vector3.ZERO, "", 1.5)
							else:
								w.art.stamp("box", w.point(p + Vector2((-11.0 if is_safe_lot else 11.0), 0.0), .09), Vector3(12.0, .10, 12.0), "36404a")
						continue
					var style := absi(row * 7 + col * 13 + sx * 3 + sz * 5) % 6
					var top_y := b.y + h + 7.
					w.solid(p, Vector2(bw, bl) * .5, top_y)
					built_towers[Vector4i(row, col, sx, sz)] = {"b": b, "h": h, "w": bw, "l": bl}
					if not visuals:
						continue
					var cfg: Dictionary = arco_styles[style]
					var yaw := float(style % 4) * PI * .5
					var swapped := (style % 2) == 1
					var vis_w := (bl if swapped else bw) * 0.93
					var vis_l := (bw if swapped else bl) * 0.93
					var vis_h := (h + 7.04) / float(cfg.roof_frac)
					w.art.stamp_glb(String(cfg.key), b - Vector3.UP * .10, Vector3(vis_w, vis_h, vis_l), Vector3(0., yaw, 0.), 3200., false)
					if h >= 42.0:
						var occ := OccluderInstance3D.new()
						var bo := BoxOccluder3D.new()
						bo.size = Vector3(vis_w * 0.78, h * 0.88, vis_l * 0.78)
						occ.occluder = bo
						occ.position = Vector3(p.x, b.y + h * 0.44, p.y)
						w.add_child(occ)
					var neon := String(cfg.neon)
					var roof_c := Vector3(p.x, top_y, p.y)
					if style == 0 or style == 4:
						w.art.stamp("ring", roof_c + Vector3(0., 0.16, 0.), Vector3(minf(bw, bl) * 0.44, 0.16, minf(bw, bl) * 0.44), neon, Vector3.ZERO, "", 2.3)
					elif style == 1 or style == 3:
						w.art.stamp("box", roof_c + Vector3(0., 0.08, 0.), Vector3(bw * 0.50, 0.16, bl * 0.50), "3b7644")
						w.art.stamp_glb("palm_lod", roof_c + Vector3(-bw * 0.12, 0.12, -bl * 0.12), Vector3.ONE * 6.2, Vector3(0., yaw, 0.), 950., false)
						w.art.stamp_glb("fern", roof_c + Vector3(bw * 0.12, 0.16, bl * 0.10), Vector3(0.52, 0.75, 0.52), Vector3(0., yaw + 1.0, 0.), 420., false)
					else:
						var blade_x := bw * (0.385 if swapped else 0.448)
						var blade_z := bl * (0.448 if swapped else 0.385)
						var corner := b + Vector3(-sx * blade_x, h * 0.54, -sz * blade_z)
						w.art.stamp("box", corner, Vector3(0.28, h * 0.40, 0.28), neon, Vector3.ZERO, "", 2.2)
						w.art.stamp("trunk", roof_c + Vector3(0.0, 4.6, 0.0), Vector3(0.38, 9.2, 0.38), String(cfg.trim))
						w.art.stamp("orb", roof_c + Vector3(0.0, 9.4, 0.0), Vector3(0.48, 0.48, 0.48), neon, Vector3.ZERO, "", 3.2)
					w.city_rooftops.append({"pos": roof_c, "half": Vector2(bw * 0.42, bl * 0.42), "h": h, "style": style, "neon": neon})
					var is_gantry_corner: bool = ((col == 0 and absi(row) == 1) or (row == 0 and absi(col) == 1)) and (float(sx) == -float(sz))
					if not is_gantry_corner:
						var lamp: Vector3 = w.point(center + Vector2(sx * 11.5, sz * 11.5))
						w.art.stamp_glb("streetlamp_pro", lamp, Vector3.ONE, Vector3(0., 0. if sx > 0 else PI, 0.), 420., false)
	var gate_specs := [
		{"off": Vector2(0., -56.), "axis": 0},
		{"off": Vector2(0., 56.), "axis": 0},
		{"off": Vector2(-56., 0.), "axis": 1},
		{"off": Vector2(56., 0.), "axis": 1},
	]
	for gs in gate_specs:
		var g_center: Vector2 = Terrain.CITY + gs.off
		var ax: int = int(gs.axis)
		var side_dir := Vector2(1.0, 0.0) if ax == 0 else Vector2(0.0, 1.0)
		var p_half := Vector2(1.2, 1.3) if ax == 0 else Vector2(1.3, 1.2)
		for sp_s: float in [-1.0, 1.0]:
			var pier_p := g_center + side_dir * (sp_s * 14.2)
			w.solid(pier_p, p_half, w.point(pier_p).y + 11.2)
	for gi_ix in [
		Vector2(0.0, -110.0) + Vector2(-11.5, 11.5), Vector2(0.0, -110.0) + Vector2(11.5, -11.5),
		Vector2(0.0, 110.0) + Vector2(-11.5, 11.5), Vector2(0.0, 110.0) + Vector2(11.5, -11.5),
		Vector2(-110.0, 0.0) + Vector2(-11.5, 11.5), Vector2(-110.0, 0.0) + Vector2(11.5, -11.5),
		Vector2(110.0, 0.0) + Vector2(-11.5, 11.5), Vector2(110.0, 0.0) + Vector2(11.5, -11.5),
	]:
		var gp_m: Vector2 = Terrain.CITY + (gi_ix as Vector2)
		w.solid(gp_m, Vector2(0.55, 0.55), w.point(gp_m).y + 6.4)
	if not visuals:
		return
	for tk: Vector4i in built_towers.keys():
		if tk.z == 1 and tk.y < 2:
			var cur_t: Dictionary = built_towers[tk]
			var nb_key := Vector4i(tk.x, tk.y + 1, -1, tk.w)
			if built_towers.has(nb_key):
				var nb_t: Dictionary = built_towers[nb_key]
				var bridge_y := 26. + float((tk.x + tk.y) & 1) * 8.
				if float(cur_t.h) >= bridge_y + 8.0 and float(nb_t.h) >= bridge_y + 8.0:
					w.art.stamp_glb("sky_bridge", Vector3(cur_t.b) + Vector3(25., bridge_y, 0.), Vector3(1.06, 1.0, 1.0), Vector3.ZERO, 1400., false)
	var plaza_c: Vector3 = w.point(Terrain.CITY + Vector2(-30., -30.))
	w.art.stamp_glb("plaza_fountain", plaza_c + Vector3(0., 0.16, 0.), Vector3.ONE, Vector3.ZERO, 650., false)
	for gs in gate_specs:
		var gc: Vector3 = w.point(Terrain.CITY + gs.off)
		var ax: int = int(gs.axis)
		var g_rot := Vector3(0.0, 0.0 if ax == 0 else PI * 0.5, 0.0)
		w.art.stamp_glb("city_gateway", gc, Vector3.ONE, g_rot, 950., false)
	var plaza_lights := [
		{"off": Vector2(-30., -30.), "y": 5.5, "col": Color("54eeff"), "energy": 5.2, "range": 52.0},
		{"off": Vector2(30., -30.), "y": 6.2, "col": Color("ffd48a"), "energy": 4.4, "range": 48.0},
		{"off": Vector2(-30., 30.), "y": 6.2, "col": Color("ffd28e"), "energy": 4.4, "range": 48.0},
		{"off": Vector2(30., 30.), "y": 6.2, "col": Color("7ae6ff"), "energy": 4.6, "range": 48.0},
		{"off": Vector2(0., 0.), "y": 8.0, "col": Color("ffe2a8"), "energy": 3.8, "range": 56.0},
	]
	for pl in plaza_lights:
		var nl := OmniLight3D.new()
		nl.position = w.point(Terrain.CITY + pl.off, float(pl.y))
		nl.light_color = pl.col
		nl.light_energy = 0.0
		nl.omni_range = float(pl.range)
		nl.omni_attenuation = 1.05
		nl.shadow_enabled = false
		nl.distance_fade_enabled = true
		nl.distance_fade_begin = 115.0
		nl.distance_fade_length = 45.0
		nl.visible = false
		w.add_child(nl)
		w.city_night_lights.append({"light": nl, "energy": float(pl.energy)})
	var tower: Vector3 = w.point(Terrain.CITY + Vector2(80., -80.))
	w.art.stamp_glb("mirror_spire", tower - Vector3.UP * .2, Vector3(0.62, 1.0, 0.62), Vector3(0., PI * .125, 0.), 4800., false)
	if w.art.glb_meshes.has("orbital_ring"):
		var spire_pivot: Node3D = w.art.node(w, tower + Vector3.UP * 206.)
		spire_pivot.rotation = Vector3(0.06, 0.4, 0.0)
		var spire_mi := MeshInstance3D.new()
		spire_mi.mesh = w.art.glb_meshes["orbital_ring"]
		spire_mi.scale = Vector3.ONE * 0.36
		spire_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		spire_mi.visibility_range_end = 4800.0
		spire_pivot.add_child(spire_mi)
		w.orbital_rings.append({"node": spire_mi, "speed": -0.22, "base_y": 0.0, "bob": 0.9})
	else:
		w.art.stamp_glb("orbital_ring", tower + Vector3.UP * 206., Vector3.ONE * 0.36, Vector3(0.06, 0.4, 0.0), 4800., false)
	for i in 14:
		build_traffic_car(w, paint[i % paint.size()], i)
	build_traffic_signals(w)


static func build_traffic_signals(w) -> void:
	w._sig_mats = {
		"ns_r": _make_sig_mat(Color("ff2828")), "ns_a": _make_sig_mat(Color("ffb020")), "ns_g": _make_sig_mat(Color("22f488")),
		"ew_r": _make_sig_mat(Color("ff2828")), "ew_a": _make_sig_mat(Color("ffb020")), "ew_g": _make_sig_mat(Color("22f488")),
	}
	var intersections := [
		{"ix": Vector2(0.0, -110.0), "axis": 0, "off": Vector2(-11.5, 11.5), "yaw": 0.0},
		{"ix": Vector2(0.0, -110.0), "axis": 1, "off": Vector2(11.5, -11.5), "yaw": -PI * 0.5},
		{"ix": Vector2(0.0, 110.0), "axis": 0, "off": Vector2(-11.5, 11.5), "yaw": 0.0},
		{"ix": Vector2(0.0, 110.0), "axis": 1, "off": Vector2(11.5, -11.5), "yaw": -PI * 0.5},
		{"ix": Vector2(-110.0, 0.0), "axis": 0, "off": Vector2(-11.5, 11.5), "yaw": 0.0},
		{"ix": Vector2(-110.0, 0.0), "axis": 1, "off": Vector2(11.5, -11.5), "yaw": -PI * 0.5},
		{"ix": Vector2(110.0, 0.0), "axis": 0, "off": Vector2(-11.5, 11.5), "yaw": 0.0},
		{"ix": Vector2(110.0, 0.0), "axis": 1, "off": Vector2(11.5, -11.5), "yaw": -PI * 0.5},
	]
	for item in intersections:
		var wp: Vector2 = Terrain.CITY + Vector2(item.ix) + Vector2(item.off)
		var g_node := TRAFFIC_GANTRY_SCENE.instantiate() as Node3D
		g_node.position = w.point(wp, 0.02)
		g_node.rotation.y = float(item.yaw)
		var pref := "ns_" if int(item.axis) == 0 else "ew_"
		for mi_n in g_node.find_children("*", "MeshInstance3D", true, false):
			var mi := mi_n as MeshInstance3D
			if not mi or not mi.mesh:
				continue
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = 420.0
			for s in mi.mesh.get_surface_count():
				var sm := mi.mesh.surface_get_material(s)
				if sm is StandardMaterial3D:
					var sn := (sm as StandardMaterial3D).resource_name.to_lower()
					if "lensred" in sn:
						mi.set_surface_override_material(s, w._sig_mats[pref + "r"])
					elif "lensamber" in sn:
						mi.set_surface_override_material(s, w._sig_mats[pref + "a"])
					elif "lensgreen" in sn:
						mi.set_surface_override_material(s, w._sig_mats[pref + "g"])
		w.add_child(g_node)
		w.traffic_lights.append({"node": g_node, "ix": Vector2(item.ix), "axis": int(item.axis)})


static func prepare_city_vehicle_parts(w, scene: PackedScene) -> Array:
	var parts: Array = []
	var tmp := scene.instantiate()
	for mi_node in tmp.find_children("*", "MeshInstance3D", true, false):
		var mi := mi_node as MeshInstance3D
		if mi and mi.mesh:
			var mdup: Mesh = mi.mesh.duplicate() as Mesh
			var tail_surfs: Array[int] = []
			var paint_surfs: Array[int] = []
			for s in mdup.get_surface_count():
				var sm := mdup.surface_get_material(s)
				if sm is StandardMaterial3D:
					var dup_m := (sm as StandardMaterial3D).duplicate() as StandardMaterial3D
					var sn := dup_m.resource_name.to_lower()
					if "bodypaint" in sn:
						paint_surfs.append(s)
						mdup.surface_set_material(s, dup_m)
					elif "glass" in sn and "taillight" not in sn:
						dup_m.albedo_color = Color(0.05, 0.10, 0.16)
						dup_m.roughness = 0.08
						dup_m.metallic = 0.32
						mdup.surface_set_material(s, dup_m)
					elif "taillight" in sn:
						tail_surfs.append(s)
						mdup.surface_set_material(s, w._city_tail_cruise_mat)
					elif "headlight" in sn or "projector" in sn or "led" in sn:
						mdup.surface_set_material(s, w._city_head_mat)
					elif "tire" in sn or "rubber" in sn or "chassis" in sn or "under" in sn or "trim" in sn or "dark" in sn or "black" in sn or dup_m.albedo_color.get_luminance() < 0.22:
						dup_m.albedo_color = Color(0.055, 0.06, 0.07)
						dup_m.roughness = 0.86
						dup_m.metallic = 0.05
						mdup.surface_set_material(s, dup_m)
					elif "rim" in sn or "alloy" in sn or "chrome" in sn or "silver" in sn or mi.name.begins_with("Wheel"):
						dup_m.albedo_color = Color(0.24, 0.27, 0.31)
						dup_m.metallic = 0.72
						dup_m.roughness = 0.30
						mdup.surface_set_material(s, dup_m)
					else:
						mdup.surface_set_material(s, dup_m)
			parts.append([mi.name, mdup, mi.position, tail_surfs, paint_surfs])
	tmp.free()
	return parts


static func build_traffic_car(w, color: String, idx := 0) -> void:
	if w._traffic_meshes.is_empty():
		w._city_head_mat = StandardMaterial3D.new()
		w._city_head_mat.albedo_color = Color(0.95, 0.97, 1.0)
		w._city_head_mat.roughness = 0.12
		w._city_head_mat.emission_enabled = true
		w._city_head_mat.emission = Color(0.95, 0.98, 1.0)
		w._city_head_mat.emission_energy_multiplier = 2.2
		w._city_tail_cruise_mat = StandardMaterial3D.new()
		w._city_tail_cruise_mat.albedo_color = Color(0.85, 0.12, 0.08)
		w._city_tail_cruise_mat.roughness = 0.18
		w._city_tail_cruise_mat.emission_enabled = true
		w._city_tail_cruise_mat.emission = Color(1.0, 0.14, 0.06)
		w._city_tail_cruise_mat.emission_energy_multiplier = 2.0
		w._city_tail_brake_mat = StandardMaterial3D.new()
		w._city_tail_brake_mat.albedo_color = Color(1.0, 0.18, 0.10)
		w._city_tail_brake_mat.roughness = 0.12
		w._city_tail_brake_mat.emission_enabled = true
		w._city_tail_brake_mat.emission = Color(1.0, 0.12, 0.05)
		w._city_tail_brake_mat.emission_energy_multiplier = 5.6
		w._traffic_car_src = preload("res://assets/vehicles/supercar.glb")
		w._traffic_sedan_src = preload("res://assets/world/traffic_sedan.glb")
		w._traffic_suv_src = preload("res://assets/world/coastal_suv.glb")
		w._traffic_meshes = prepare_city_vehicle_parts(w, w._traffic_car_src)
		w._traffic_sedan_meshes = prepare_city_vehicle_parts(w, w._traffic_sedan_src)
		w._traffic_suv_meshes = prepare_city_vehicle_parts(w, w._traffic_suv_src)
	var archetype := idx % 4
	var is_taxi := archetype == 0
	var is_sedan := archetype == 1
	var is_suv := archetype == 2
	var sedan_paints: Array[String] = ["e4ebf2", "24405c", "7c8c9c", "1e8a74"]
	var suv_paints: Array[String] = ["2a6e64", "d8843c", "3a526a", "c6d2dc"]
	var body_hex: String = "f0b828" if is_taxi else (sedan_paints[idx % 4] if is_sedan else (suv_paints[idx % 4] if is_suv else color))
	var n: Node3D = w.art.node(w)
	var paint_mat: Material = w.art.paint(body_hex, 0., "lacquer")
	var tail_refs: Array = []
	var src_parts: Array = w._traffic_sedan_meshes if (is_taxi or is_sedan) else (w._traffic_suv_meshes if is_suv else w._traffic_meshes)
	for entry in src_parts:
		var part := MeshInstance3D.new()
		part.mesh = entry[1]
		part.position = entry[2]
		if entry[0] == "BodyPaint":
			part.material_override = paint_mat
		else:
			for ps: int in entry[4]:
				part.set_surface_override_material(ps, paint_mat)
		part.visibility_range_end = 260.
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(part)
		for ts: int in entry[3]:
			tail_refs.append([part, ts])
	if is_taxi:
		var ts_pod: Node3D = preload("res://assets/props/taxi_sign_pro.glb").instantiate() as Node3D
		ts_pod.name = "TaxiSignPro"
		ts_pod.position = Vector3(0.0, 1.44, 0.04)
		for mn in ts_pod.find_children("*", "MeshInstance3D", true, false):
			var mi := mn as MeshInstance3D
			if mi:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.visibility_range_end = 220.0
		n.add_child(ts_pod)
	var sh: Node3D = w.art.blob(n, Vector2(3.72, 6.48), true)
	sh.position.y = .04
	sh.visibility_range_end = 180.
	var sign_dir := 1. if idx % 2 == 0 else -1.
	var grid_idx := (idx % 5) - 2
	var lane := float(grid_idx) * 110. + sign_dir * (7.8 if grid_idx == 0 else 4.8)
	var along := fposmod(float(idx) * 116.0, 480.0) - 240.0
	var axis := 0 if idx < 8 else 1
	var p := Vector2(lane, -along * sign_dir) if axis == 0 else Vector2(along * sign_dir, lane)
	n.position = w.point(Terrain.CITY + p)
	n.rotation.y = (0. if axis == 0 else -PI * .5) + (0. if sign_dir > 0. else PI)
	var coupe_names: Array[String] = ["镜海超跑", "赤霞轿跑", "青澜跑车", "琥珀GT", "午夜巡航车", "珊瑚敞篷车", "翡翠概念车"]
	var car_label: String = "镜海出租车" if is_taxi else ("都市通勤轿车" if is_sedan else ("海岸越野SUV" if is_suv else coupe_names[idx % coupe_names.size()]))
	w.traffic.append({
		"node": n, "lane": lane, "along": along, "dir": sign_dir, "axis": axis,
		"base_speed": (11.2 if is_taxi else (12.2 if is_sedan else (11.8 if is_suv else 13.8))) + float(idx) * 0.28,
		"speed": 12.5 + float(idx) * 0.28,
		"paint": body_hex, "label": car_label, "archetype": "taxi" if is_taxi else ("sedan" if is_sedan else ("suv" if is_suv else "coupe")),
		"stopped_t": 0.0, "hidden_t": 0.0, "bubble": "", "bubble_t": 0.0,
		"braking": false, "tail_refs": tail_refs,
	})
