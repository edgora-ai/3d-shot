extends RefCounted
## Layer 3 Skywake Living World Population Builder (Seabird Flocks, Citizens, Props, Streetlamps & Neon Crew).
## Extracted from world_life.gd to enforce the <= 1,200 LOC module ceiling with zero API change.

const Art = preload("res://platform/render/art.gd")


static func build_bird_flocks(wl) -> void:
	var world = wl.world
	var rng: RandomNumberGenerator = wl.rng
	var spots := [
		world.START + Vector2(-2.5, -18.5),
		world.START + Vector2(21.5, -26.0),
		Vector2(-14.0, 558.0),
		Vector2(28.0, 488.0),
		world.CITY + Vector2(-38.0, 46.0),
		world.CITY + Vector2(52.0, -28.0),
		world.CITY + Vector2(-92.0, -72.0),
		Vector2(-836.0, 326.0),
		Vector2(1696.0, 158.0),
		Vector2(2620.0, 195.0),
	]
	for f_idx in spots.size():
		var center_xz: Vector2 = spots[f_idx]
		var gh: float = world.height(center_xz)
		if gh < world.SEA + 0.6:
			continue
		var count := 6
		var members: Array[Dictionary] = []
		for _bi in count:
			var ang := rng.randf() * TAU
			var rad := rng.randf_range(0.7, 4.4)
			var bxz := center_xz + Vector2(cos(ang), sin(ang)) * rad
			var by: float = world.height(bxz)
			if by < world.SEA + 0.4:
				bxz = center_xz
				by = gh
			var root: Node3D = wl.SEABIRD_SCENE.instantiate()
			root.position = Vector3(bxz.x, by + 0.16, bxz.y)
			root.rotation.y = rng.randf() * TAU
			var sc := rng.randf_range(0.36, 0.48)
			root.scale = Vector3.ONE * sc
			for mi_n in root.find_children("*", "MeshInstance3D", true, false):
				var mi := mi_n as MeshInstance3D
				if mi:
					if mi.mesh:
						if not wl._bird_meshes.has(mi.name):
							wl._bird_meshes[mi.name] = Art.merge_flat_mesh(mi.mesh)
						mi.mesh = wl._bird_meshes[mi.name]
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					mi.visibility_range_end = 88.0
			wl.add_child(root)
			var wl_n := root.find_child("WingL", true, false) as Node3D
			var wr_n := root.find_child("WingR", true, false) as Node3D
			if wl_n:
				wl_n.rotation = Vector3(-0.08, 1.28, -0.14)
			if wr_n:
				wr_n.rotation = Vector3(-0.08, -1.28, 0.14)
			members.append({
				"node": root, "wl": wl_n, "wr": wr_n, "home": Vector3(bxz.x, by + 0.16, bxz.y),
				"pos": Vector3(bxz.x, by + 0.16, bxz.y), "vel": Vector3.ZERO,
				"phase": rng.randf() * TAU, "orbit_a": rng.randf() * TAU, "orbit_r": rng.randf_range(12., 26.),
				"orbit_h": rng.randf_range(11., 24.), "peck_t": rng.randf_range(0.4, 2.5),
			})
		wl.flocks.append({
			"home": Vector3(center_xz.x, gh + 0.2, center_xz.y),
			"state": 0,
			"timer": 0.0,
			"members": members,
		})


static func build_citizens(wl) -> void:
	var world = wl.world
	var art = wl.art
	var rng: RandomNumberGenerator = wl.rng
	var roster := [
		{"name": "阿林", "pos": world.START + Vector2(-22.4, -44.0), "patrol": 8.0, "model": 0, "suit": Color(0.55, 0.86, 1.08), "hair": Color(0.75, 0.85, 1.0)},
		{"name": "小满", "pos": world.START + Vector2(-21.5, -58.5), "patrol": 6.0, "model": 1, "suit": Color(1.12, 0.76, 0.72), "hair": Color(1.05, 0.85, 0.78)},
		{"name": "老周", "pos": world.START + Vector2(26.0, -30.0), "patrol": 9.0, "model": 0, "suit": Color(1.08, 0.88, 0.56), "hair": Color(0.88, 0.86, 0.82)},
		{"name": "悠悠", "pos": world.START + Vector2(-6.5, -24.0), "patrol": 8.0, "model": 1, "suit": Color(0.66, 1.04, 0.90), "hair": Color(0.82, 0.96, 1.04)},
		{"name": "晓东", "pos": world.START + Vector2(8.5, -14.0), "patrol": 7.0, "model": 0, "suit": Color(0.74, 0.98, 0.84), "hair": Color(0.82, 0.78, 0.72)},
		{"name": "白露", "pos": world.START + Vector2(-12.0, -36.0), "patrol": 8.0, "model": 1, "suit": Color(1.06, 0.86, 1.08), "hair": Color(0.95, 0.90, 1.02)},
		{"name": "大宇", "pos": world.START + Vector2(16.0, -48.0), "patrol": 10.0, "model": 0, "suit": Color(1.10, 0.74, 0.58), "hair": Color(0.76, 0.70, 0.66)},
		{"name": "清荷", "pos": Vector2(-28.0, 486.0), "patrol": 10.0, "model": 1, "suit": Color(0.68, 0.96, 1.10), "hair": Color(0.84, 0.92, 1.0)},
		{"name": "可欣", "pos": world.CITY + Vector2(-12.0, -10.0), "patrol": 7.0, "model": 1, "suit": Color(1.14, 0.82, 0.74), "hair": Color(1.04, 0.88, 0.82)},
		{"name": "俊豪", "pos": world.CITY + Vector2(12.0, -10.0), "patrol": 8.0, "model": 0, "suit": Color(0.56, 0.84, 1.12), "hair": Color(0.74, 0.80, 0.94)},
		{"name": "语嫣", "pos": world.CITY + Vector2(14.0, 14.0), "patrol": 9.0, "model": 1, "suit": Color(0.62, 1.08, 0.98), "hair": Color(0.90, 0.96, 1.04)},
		{"name": "辰逸", "pos": world.CITY + Vector2(-15.0, 22.0), "patrol": 6.5, "model": 0, "suit": Color(1.08, 0.90, 0.60), "hair": Color(0.86, 0.82, 0.76)},
		{"name": "米娅", "pos": world.CITY + Vector2(16.0, 24.0), "patrol": 7.0, "model": 1, "suit": Color(1.12, 0.74, 0.94), "hair": Color(1.06, 0.84, 0.96)},
		{"name": "凯文", "pos": world.CITY + Vector2(-22.0, -13.0), "patrol": 6.0, "model": 0, "suit": Color(0.86, 0.92, 1.00), "hair": Color(0.90, 0.94, 0.98)},
		{"name": "若曦", "pos": world.CITY + Vector2(22.0, -13.0), "patrol": 6.0, "model": 1, "suit": Color(0.76, 1.06, 0.78), "hair": Color(0.88, 0.94, 0.84)},
		{"name": "梓涵", "pos": world.CITY + Vector2(0.0, 38.0), "patrol": 14.0, "model": 1, "suit": Color(1.08, 0.78, 0.62), "hair": Color(0.96, 0.82, 0.74)},
		{"name": "浩然", "pos": world.CITY + Vector2(-38.0, 0.0), "patrol": 14.0, "model": 0, "suit": Color(0.58, 0.92, 1.06), "hair": Color(0.72, 0.86, 0.98)},
		{"name": "沐雪", "pos": world.CITY + Vector2(38.0, 0.0), "patrol": 14.0, "model": 1, "suit": Color(0.94, 0.78, 1.14), "hair": Color(0.98, 0.88, 1.10)},
		{"name": "宇轩", "pos": world.CITY + Vector2(0.0, -38.0), "patrol": 14.0, "model": 0, "suit": Color(1.06, 0.84, 0.56), "hair": Color(0.86, 0.78, 0.68)},
		{"name": "阿杰", "pos": world.CITY + Vector2(-42.0, 52.0), "patrol": 18.0, "model": 0, "suit": Color(0.60, 0.78, 1.10), "hair": Color(0.72, 0.78, 0.92)},
		{"name": "晴子", "pos": world.CITY + Vector2(44.0, 48.0), "patrol": 18.0, "model": 1, "suit": Color(1.14, 0.78, 0.94), "hair": Color(1.06, 0.82, 0.90)},
		{"name": "明叔", "pos": world.CITY + Vector2(-46.0, -48.0), "patrol": 16.0, "model": 0, "suit": Color(0.84, 0.90, 0.96), "hair": Color(0.95, 0.96, 0.98)},
		{"name": "思琪", "pos": world.CITY + Vector2(56.0, -52.0), "patrol": 16.0, "model": 1, "suit": Color(0.60, 1.08, 1.00), "hair": Color(0.88, 0.94, 1.0)},
		{"name": "子轩", "pos": world.CITY + Vector2(8.0, 134.0), "patrol": 20.0, "model": 0, "suit": Color(1.12, 0.74, 0.52), "hair": Color(0.82, 0.74, 0.68)},
		{"name": "夏沫", "pos": world.CITY + Vector2(-104.0, 12.0), "patrol": 16.0, "model": 1, "suit": Color(0.92, 0.74, 1.14), "hair": Color(0.96, 0.84, 1.10)},
		{"name": "星河", "pos": world.CITY + Vector2(62.0, -68.0), "patrol": 12.0, "model": 0, "suit": Color(0.66, 0.98, 1.12), "hair": Color(0.80, 0.94, 1.06)},
		{"name": "行人·乐瑶", "pos": world.CITY + Vector2(-10.6, 22.0), "patrol": 10.8, "model": 1, "suit": Color(1.12, 0.86, 0.62), "hair": Color(0.98, 0.86, 0.76), "cross": Vector2(1.0, 0.0)},
		{"name": "行人·明宇", "pos": world.CITY + Vector2(10.6, 22.0), "patrol": 10.8, "model": 0, "suit": Color(0.62, 0.92, 1.12), "hair": Color(0.78, 0.84, 0.96), "cross": Vector2(-1.0, 0.0)},
		{"name": "行人·思语", "pos": world.CITY + Vector2(-10.6, -22.0), "patrol": 10.8, "model": 1, "suit": Color(0.76, 1.08, 0.88), "hair": Color(0.90, 0.96, 0.90), "cross": Vector2(1.0, 0.0)},
		{"name": "行人·泽楷", "pos": world.CITY + Vector2(10.6, -22.0), "patrol": 10.8, "model": 0, "suit": Color(1.06, 0.76, 0.94), "hair": Color(0.92, 0.82, 0.94), "cross": Vector2(-1.0, 0.0)},
		{"name": "阿凯", "pos": Vector2(-832.0, 322.0), "patrol": 11.0, "model": 0, "suit": Color(1.08, 0.62, 0.54), "hair": Color(0.90, 0.72, 0.64)},
		{"name": "陆远", "pos": Vector2(1742.0, 170.0), "patrol": 12.0, "model": 0, "suit": Color(1.06, 0.88, 0.54), "hair": Color(0.85, 0.80, 0.74)},
		{"name": "椰子", "pos": Vector2(2628.0, 184.0), "patrol": 14.0, "model": 1, "suit": Color(1.14, 0.76, 0.62), "hair": Color(1.04, 0.88, 0.72)},
		{"name": "海生", "pos": Vector2(2510.0, -2420.0), "patrol": 16.0, "model": 0, "suit": Color(0.62, 0.86, 1.08), "hair": Color(0.76, 0.84, 0.94)},
		{"name": "雪见", "pos": Vector2(268.0, 2940.0), "patrol": 12.0, "model": 1, "suit": Color(1.12, 0.84, 0.96), "hair": Color(1.0, 0.90, 0.98)},
		{"name": "林夕", "pos": Vector2(-972.0, -776.0), "patrol": 10.0, "model": 1, "suit": Color(0.74, 0.94, 1.12), "hair": Color(0.88, 0.96, 1.04)},
	]
	var is_pacific: bool = world.map_id == world.MapId.PACIFIC
	for idx in roster.size():
		var info: Dictionary = roster[idx]
		var is_cross_item: bool = info.has("cross")
		if not is_pacific:
			if is_cross_item:
				continue
			if Vector2(info.pos).distance_to(world.CITY) < 220.0:
				continue
			if idx < 8 and idx > 2:
				continue
		var home_xz: Vector2 = Vector2(info.pos) if is_cross_item else wl._find_clear_citizen_spot(info.pos)
		var gh: float = world.height(home_xz)
		if gh < world.SEA + 0.8:
			continue
		var root: Node3D = art.node(wl, Vector3(home_xz.x, gh, home_xz.y))
		var c_shad: Node3D = art.blob(root, Vector2(0.92, 0.92))
		c_shad.position.y = 0.045
		var m_idx: int = int(info.model) % wl.CITIZEN_SCENES.size()
		var inst: Node3D = wl.CITIZEN_SCENES[m_idx].instantiate()
		if m_idx == 1:
			inst.scale = Vector3.ONE * 0.965
		root.add_child(inst)
		var suit_tint: Color = info.suit
		var hair_tint: Color = info.hair
		var palette_bucket := idx % 6
		for mi_n in inst.find_children("*", "MeshInstance3D", true, false):
			var mi := mi_n as MeshInstance3D
			if not mi or not mi.mesh:
				continue
			var nlow := mi.name.to_lower()
			if "skywake" in nlow or "aero" in nlow:
				mi.visible = false
				continue
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = 24.0 if "face" in nlow else 68.0
			for s in mi.mesh.get_surface_count():
				var m := mi.mesh.surface_get_material(s)
				if not m is StandardMaterial3D:
					continue
				var src_m := m as StandardMaterial3D
				var mlow := src_m.resource_name.to_lower()
				var mtype := 0
				if "eye" in mlow or "highlight" in mlow:
					mtype = 3
				elif "hair" in mlow:
					mtype = 2
				elif "skin" in mlow or "face" in mlow or "body" in mlow:
					mtype = 1
				var ckey := str(m_idx, ":", src_m.resource_name, ":", palette_bucket if (mtype == 0 or mtype == 2) else 0)
				if not wl._cit_mat_cache.has(ckey):
					var sm := ShaderMaterial.new()
					sm.resource_name = src_m.resource_name
					var use_a := src_m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or "lash" in mlow or "brow" in mlow or "eyeline" in mlow or "highlight" in mlow or "extra" in mlow or "hair" in mlow
					sm.shader = wl.ANIME_SHADER if use_a else preload("res://shaders/anime_char_opaque.gdshader")
					sm.set_shader_parameter("has_tex", src_m.albedo_texture != null)
					if src_m.albedo_texture:
						sm.set_shader_parameter("albedo_tex", src_m.albedo_texture)
					if use_a:
						sm.set_shader_parameter("use_alpha", true)
					var tint := src_m.albedo_color
					if mtype == 2:
						tint = tint * hair_tint
					elif mtype == 0:
						tint = tint * suit_tint
					sm.set_shader_parameter("albedo_tint", tint)
					sm.set_shader_parameter("mat_type", mtype)
					sm.set_shader_parameter("rough_val", 0.14 if mtype == 3 else (0.44 if mtype == 2 else 0.62))
					sm.set_shader_parameter("rim_strength", 0.34 if mtype == 2 else 0.24)
					wl._cit_mat_cache[ckey] = sm
				mi.set_surface_override_material(s, wl._cit_mat_cache[ckey])
		var ap: AnimationPlayer = null
		var skel: Skeleton3D = null
		var clips := {"idle": "", "walk": "", "run": ""}
		var skels := inst.find_children("*", "Skeleton3D", true, false)
		if not skels.is_empty():
			skel = skels[0] as Skeleton3D
		var aps := inst.find_children("*", "AnimationPlayer", true, false)
		if not aps.is_empty():
			ap = aps[0] as AnimationPlayer
			ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
			for aname in ap.get_animation_list():
				var ln := String(aname).to_lower()
				var anim := ap.get_animation(aname)
				if anim:
					anim.loop_mode = Animation.LOOP_LINEAR
				if "idle" in ln:
					clips["idle"] = String(aname)
				elif "walk" in ln:
					clips["walk"] = String(aname)
				elif "run" in ln:
					clips["run"] = String(aname)
			if not clips["walk"].is_empty():
				ap.play(clips["walk"])
				ap.advance(rng.randf_range(0.0, 1.0))
			ap.active = false
		var arm_r_idx := skel.find_bone("J_Bip_R_UpperArm") if skel else -1
		var elb_r_idx := skel.find_bone("J_Bip_R_LowerArm") if skel else -1
		var arm_l_idx := skel.find_bone("J_Bip_L_UpperArm") if skel else -1
		var elb_l_idx := skel.find_bone("J_Bip_L_LowerArm") if skel else -1
		var head_idx := skel.find_bone("J_Bip_C_Head") if skel else -1
		var umb: Node3D = art.node(root, Vector3(-0.22, 1.04, -0.20))
		umb.rotation = Vector3(-0.14, 0.0, 0.10)
		var u_col: String = wl.UMBRELLA_COLORS[idx % wl.UMBRELLA_COLORS.size()]
		if not wl._umbrella_mats.has(u_col):
			var um := StandardMaterial3D.new()
			um.albedo_color = Color(u_col)
			um.metallic = 0.06
			um.roughness = 0.42
			um.cull_mode = BaseMaterial3D.CULL_DISABLED
			wl._umbrella_mats[u_col] = um
		var u_mat: StandardMaterial3D = wl._umbrella_mats[u_col]
		var u_inst: Node3D = wl.UMBRELLA_SCENE.instantiate() as Node3D
		u_inst.name = "RainUmbrellaPro"
		for mn in u_inst.find_children("*", "MeshInstance3D", true, false):
			var mi := mn as MeshInstance3D
			if not mi or not mi.mesh:
				continue
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = 95.0
			for s in mi.mesh.get_surface_count():
				var sm := mi.mesh.surface_get_material(s)
				if sm is StandardMaterial3D and "umbrellacanopy" in sm.resource_name.to_lower():
					mi.set_surface_override_material(s, u_mat)
		umb.add_child(u_inst)
		umb.visible = false
		var patrol_dir: Vector2 = Vector2(info.get("cross", Vector2.from_angle(float(idx) * 1.15 + 0.4)))
		var is_cross: bool = info.has("cross")
		wl.citizens.append({
			"name": String(info.name), "crosswalk": is_cross, "cross_axis": patrol_dir, "cross_center": Vector2(info.pos).lerp(Vector2(world.CITY.x, Vector2(info.pos).y), 1.0 if is_cross else 0.0),
			"node": root, "inst": inst, "umbrella": umb, "ap": ap, "skel": skel, "clips": clips, "cur_clip": "walk",
			"arm_r": arm_r_idx, "elb_r": elb_r_idx, "arm_l": arm_l_idx, "elb_l": elb_l_idx, "head_b": head_idx,
			"home": home_xz, "pos": home_xz, "dir": patrol_dir, "patrol": float(info.patrol),
			"walk_t": rng.randf() * TAU, "speed": rng.randf_range(1.25, 1.72),
			"state": 0,
			"react_timer": 0.0, "flee_dir": Vector2.RIGHT, "hop_y": 0.0,
			"hit_stagger": 0.0, "hit_vel": Vector2.ZERO, "hit_lean": Vector2.ZERO,
			"down_t": 0.0, "recover_t": 0.0, "down_roll": 0.0,
			"greet_t": 0.0, "pause_t": rng.randf_range(0.0, 2.5), "stroll_t": rng.randf_range(5.0, 11.0),
			"pair_idx": -1, "pair_cd": rng.randf_range(4.0, 10.0), "wary_t": 0.0, "greet_cd": 0.0,
			"bubble": "", "bubble_time": 0.0, "bubble_col": Color("fff7dc"),
			"chat_cd": rng.randf_range(1.2, 5.5),
			"talked": false,
			"tip_idx": idx % wl.CITIZEN_CHAT_TIPS.size(),
		})


static func build_knockable_props(wl) -> void:
	var world = wl.world
	var art = wl.art
	var spots := [
		{"pos": world.START + Vector2(9.2, -9.5), "kind": 0},
		{"pos": world.START + Vector2(9.6, -13.0), "kind": 0},
		{"pos": world.START + Vector2(10.0, -16.5), "kind": 0},
		{"pos": world.START + Vector2(-11.0, -49.5), "kind": 1},
		{"pos": world.START + Vector2(-9.5, -51.2), "kind": 1},
		{"pos": world.START + Vector2(-24.8, -56.0), "kind": 2},
		{"pos": world.START + Vector2(23.5, -21.0), "kind": 0},
		{"pos": world.START + Vector2(24.0, -25.0), "kind": 0},
		{"pos": world.CITY + Vector2(-50.0, 32.0), "kind": 0},
		{"pos": world.CITY + Vector2(-50.0, 36.0), "kind": 0},
		{"pos": world.CITY + Vector2(48.0, -18.0), "kind": 1},
		{"pos": world.CITY + Vector2(50.2, -18.5), "kind": 1},
		{"pos": world.CITY + Vector2(-12.0, 114.0), "kind": 0},
		{"pos": world.CITY + Vector2(-8.5, 114.0), "kind": 0},
		{"pos": Vector2(1696.0, 158.0), "kind": 0},
		{"pos": Vector2(1700.0, 158.2), "kind": 0},
		{"pos": Vector2(1704.0, 158.4), "kind": 0},
		{"pos": Vector2(2622.0, 188.0), "kind": 2},
		{"pos": Vector2(2624.5, 190.0), "kind": 2},
		{"pos": Vector2(-834.0, 318.0), "kind": 1},
	]
	var is_pacific_props: bool = world.map_id == world.MapId.PACIFIC
	for item in spots:
		var p2: Vector2 = item.pos
		var kind: int = item.kind
		if not is_pacific_props:
			if kind == 0:
				continue
			if p2.distance_to(world.CITY) < 220.0:
				continue
		var gh: float = world.height(p2)
		if gh < world.SEA + 0.6:
			continue
		var root: Node3D = art.node(wl, Vector3(p2.x, gh, p2.y))
		if kind == 0:
			var cone_inst: Node3D = wl.ROAD_CONE_SCENE.instantiate() as Node3D
			cone_inst.name = "RoadConePro"
			for mn in cone_inst.find_children("*", "MeshInstance3D", true, false):
				var mi := mn as MeshInstance3D
				if mi:
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					mi.visibility_range_end = 115.0
			root.add_child(cone_inst)
		elif kind == 1:
			var cask_inst: Node3D = wl.CEDAR_CASK_SCENE.instantiate() as Node3D
			cask_inst.name = "CedarCaskPro"
			for mn in cask_inst.find_children("*", "MeshInstance3D", true, false):
				var mi := mn as MeshInstance3D
				if mi:
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					mi.visibility_range_end = 120.0
			root.add_child(cask_inst)
		else:
			var drum_inst: Node3D = wl.HARBOR_DRUM_SCENE.instantiate() as Node3D
			drum_inst.name = "HarborDrumPro"
			for mn in drum_inst.find_children("*", "MeshInstance3D", true, false):
				var mi := mn as MeshInstance3D
				if mi:
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					mi.visibility_range_end = 120.0
			root.add_child(drum_inst)
		wl.props.append({
			"node": root, "kind": kind, "home": Vector3(p2.x, gh, p2.y),
			"pos": Vector3(p2.x, gh, p2.y), "vel": Vector3.ZERO, "rot": Vector3.ZERO, "rvel": Vector3.ZERO,
			"knocked": false, "settle_t": 0.0,
		})


static func build_smashable_lamps(wl) -> void:
	var world = wl.world
	var art = wl.art
	var lamp_spots := [
		{"pos": world.START + Vector2(19.0, -21.0), "yaw": 0.2},
		{"pos": world.START + Vector2(21.5, -34.0), "yaw": 0.35},
		{"pos": world.START + Vector2(-10.5, -45.5), "yaw": -2.4},
		{"pos": Vector2(36.0, 492.0), "yaw": 0.4},
		{"pos": Vector2(54.0, 464.0), "yaw": 0.5},
		{"pos": world.CITY + Vector2(-54.0, 48.0), "yaw": 0.0},
		{"pos": world.CITY + Vector2(-54.0, 14.0), "yaw": 0.0},
		{"pos": world.CITY + Vector2(54.0, 48.0), "yaw": PI},
		{"pos": world.CITY + Vector2(54.0, -24.0), "yaw": PI},
		{"pos": world.CITY + Vector2(-18.0, 122.0), "yaw": -1.57},
		{"pos": world.CITY + Vector2(22.0, 122.0), "yaw": -1.57},
		{"pos": Vector2(1736.0, 166.0), "yaw": 1.4},
		{"pos": Vector2(1756.0, 168.0), "yaw": 1.4},
		{"pos": Vector2(2616.0, 192.0), "yaw": -1.6},
	]
	var hmat := ShaderMaterial.new()
	hmat.shader = preload("res://shaders/lamp_halo.gdshader")
	var cone_mesh := CylinderMesh.new()
	cone_mesh.top_radius = 0.22
	cone_mesh.bottom_radius = 2.65
	cone_mesh.height = 6.2
	cone_mesh.radial_segments = 16
	cone_mesh.cap_top = false
	cone_mesh.cap_bottom = false
	for item in lamp_spots:
		var p2: Vector2 = item.pos
		var gh: float = world.height(p2)
		if gh < world.SEA + 0.6:
			continue
		var root: Node3D = art.node(wl, Vector3(p2.x, gh, p2.y))
		root.rotation.y = float(item.yaw)
		var pole: Node3D = wl.LAMP_SCENE.instantiate()
		for mi_n in pole.find_children("*", "MeshInstance3D", true, false):
			var mi := mi_n as MeshInstance3D
			if mi:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.visibility_range_end = 280.0
		root.add_child(pole)
		var bulb: MeshInstance3D = art.piece(root, "orb", Vector3(-2.35, 7.42, 0.0), Vector3(0.56, 0.16, 0.36), "ffe6a4", 4.2)
		bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bulb.visibility_range_end = 260.0
		var halo := MeshInstance3D.new()
		halo.mesh = cone_mesh
		halo.material_override = hmat
		halo.position = Vector3(-2.35, 4.30, 0.0)
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		halo.visibility_range_end = 190.0
		root.add_child(halo)
		bulb.visible = false
		halo.visible = false
		wl.lamps.append({
			"node": root, "bulb": bulb, "halo": halo,
			"home": Vector3(p2.x, gh, p2.y), "home_yaw": float(item.yaw),
			"pos": Vector3(p2.x, gh, p2.y), "vel": Vector3.ZERO,
			"rot": Vector3(0., float(item.yaw), 0.), "rvel": Vector3.ZERO,
			"broken": false, "settle_t": 0.0,
		})


static func build_neon_crew(wl) -> void:
	var art = wl.art
	if wl._crew_meshes.is_empty():
		var tmp: Node3D = wl.CAR_SCENE.instantiate()
		for mi_n in tmp.find_children("*", "MeshInstance3D", true, false):
			var mi := mi_n as MeshInstance3D
			if mi and mi.mesh:
				wl._crew_meshes.append([mi.name, mi.mesh, mi.position])
		tmp.free()
	var crew_cfg := [
		{"paint": "ff2e88", "neon": "ff3ca8", "dist": 120.0, "lane": -2.4, "spd": 31.5},
		{"paint": "00d4ff", "neon": "4cf6ff", "dist": 102.0, "lane": 2.4, "spd": 31.5},
		{"paint": "ffaa1e", "neon": "ffd652", "dist": 84.0, "lane": -2.4, "spd": 31.5},
		{"paint": "20e078", "neon": "5cffaa", "dist": 66.0, "lane": 2.4, "spd": 31.5},
	]
	var pool_sh: Shader = preload("res://shaders/neon_pool.gdshader")
	var pool_mesh := PlaneMesh.new()
	pool_mesh.size = Vector2(3.6, 5.8)
	for cfg in crew_cfg:
		var car_root: Node3D = art.node(wl)
		var paint_mat: Material = art.paint(String(cfg.paint), 0., "lacquer")
		for entry in wl._crew_meshes:
			var part := MeshInstance3D.new()
			part.mesh = entry[1]
			part.position = entry[2]
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			part.visibility_range_end = 420.0
			var pname := String(entry[0]).to_lower()
			if "body" in pname or "paint" in pname or "hood" in pname or "door" in pname or "fender" in pname:
				part.material_override = paint_mat
			car_root.add_child(part)
		var ncol := String(cfg.neon)
		var under_l: MeshInstance3D = art.piece(car_root, "box", Vector3(-0.74, 0.14, 0.15), Vector3(0.06, 0.05, 1.72), ncol, 4.2)
		var under_r: MeshInstance3D = art.piece(car_root, "box", Vector3(0.74, 0.14, 0.15), Vector3(0.06, 0.05, 1.72), ncol, 4.2)
		var under_f: MeshInstance3D = art.piece(car_root, "box", Vector3(0.0, 0.18, -1.95), Vector3(1.72, 0.06, 0.08), ncol, 4.2)
		var tail_bar: MeshInstance3D = art.piece(car_root, "box", Vector3(0.0, 0.72, 2.08), Vector3(1.66, 0.09, 0.08), "ff2a3a", 4.6)
		var hl_l: MeshInstance3D = art.piece(car_root, "orb", Vector3(-0.68, 0.64, -2.06), Vector3(0.24, 0.14, 0.18), "eefaff", 4.5)
		var hl_r: MeshInstance3D = art.piece(car_root, "orb", Vector3(0.68, 0.64, -2.06), Vector3(0.24, 0.14, 0.18), "eefaff", 4.5)
		var pool := MeshInstance3D.new()
		pool.mesh = pool_mesh
		pool.position = Vector3(0.0, 0.09, 0.0)
		var pmat := ShaderMaterial.new()
		pmat.shader = pool_sh
		var gc := Color(ncol)
		pmat.set_shader_parameter("glow_col", Vector3(gc.r, gc.g, gc.b))
		pool.material_override = pmat
		pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pool.visibility_range_end = 260.0
		car_root.add_child(pool)
		for g in [under_l, under_r, under_f, tail_bar, hl_l, hl_r]:
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			g.visibility_range_end = 360.0
		car_root.visible = false
		wl.neon_crew.append({
			"node": car_root, "dist": float(cfg.dist), "lane": float(cfg.lane),
			"spd": float(cfg.spd), "neon": ncol,
		})
