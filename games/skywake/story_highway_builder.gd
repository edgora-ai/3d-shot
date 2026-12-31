extends RefCounted
## Layer 3 Skywake Highway Landmarks, Speed-Trap Gates & Coastal Loop Traffic Builder.
## Extracted from story.gd to enforce the <= 1,200 LOC module ceiling with zero API change.


static func build_highway_landmarks(s) -> void:
	var world = s.world
	var art = s.art
	if world.map_id != world.MapId.PACIFIC:
		return
	var total: float = world.track.get_baked_length()
	for i in 8:
		var d := fposmod(160.0 + float(i) * (total / 8.0), total)
		var side := 1.0 if i % 2 == 0 else -1.0
		var spot: Dictionary = s._snap_road_side(d, side, 15.8, 12)
		if spot.ok:
			var face_dir: Vector2 = (-spot.fwd * 0.82 - spot.right * side * 0.56).normalized()
			var byaw := atan2(-face_dir.x, -face_dir.y)
			var bca := cos(byaw)
			var bsa := sin(byaw)
			var bb_max: float = float(spot.pos.y)
			var bb_min: float = bb_max
			for bx_o: float in [-4.8, 4.8]:
				for bz_o: float in [-1.2, 1.2]:
					var bp_c: Vector2 = (spot.p as Vector2) + Vector2(bx_o * bca + bz_o * bsa, -bx_o * bsa + bz_o * bca)
					var bh_c: float = float(world.height(bp_c))
					bb_max = maxf(bb_max, bh_c)
					bb_min = minf(bb_min, bh_c)
			var bb_top := bb_max + 0.06
			var bb_ph := maxf(1.8, (bb_max - bb_min) + 1.8)
			art.stamp("box", Vector3(spot.pos.x, bb_top - bb_ph * 0.5 - 0.04, spot.pos.z), Vector3(10.2, bb_ph, 2.8), "485664", Vector3(0.0, byaw, 0.0))
			art.stamp_glb("neon_billboard", Vector3(spot.pos.x, bb_top, spot.pos.z), Vector3.ONE, Vector3(0.0, byaw, 0.0), 1400.0, false)
			s._add_collider(spot.p, Vector2(5.06, 1.50), byaw, bb_top - bb_ph, bb_ph + 10.25, "环海广告牌")

	for i in 7:
		var d := fposmod(95.0 + float(i) * (total / 7.0), total)
		var side := -1.0 if i % 2 == 0 else 1.0
		var spot: Dictionary = s._snap_road_side(d, side, 11.4, 10)
		if spot.ok:
			var syaw: float = float(spot.yaw)
			var sca := cos(syaw)
			var ssa := sin(syaw)
			var bs_max: float = float(spot.pos.y)
			var bs_min: float = bs_max
			for sx_o: float in [-2.9, 2.6]:
				for sz_o: float in [-1.2, 1.2]:
					var sp_c: Vector2 = (spot.p as Vector2) + Vector2(sx_o * sca + sz_o * ssa, -sx_o * ssa + sz_o * sca)
					var sh_c: float = float(world.height(sp_c))
					bs_max = maxf(bs_max, sh_c)
					bs_min = minf(bs_min, sh_c)
			var bs_top := bs_max + 0.04
			var bs_ph := maxf(1.2, (bs_max - bs_min) + 1.2)
			art.stamp("box", Vector3(spot.pos.x, bs_top - bs_ph * 0.5 - 0.02, spot.pos.z), Vector3(5.9, bs_ph, 2.7), "586470", Vector3(0.0, syaw, 0.0))
			art.stamp_glb("bus_shelter", Vector3(spot.pos.x, bs_top, spot.pos.z), Vector3.ONE, Vector3(0.0, syaw, 0.0), 680.0, false)
			s._add_collider(spot.p, Vector2(2.82, 1.22), syaw, bs_top - bs_ph, bs_ph + 3.2, "海岸候车亭")
			var vk_p: Vector2 = spot.p + spot.fwd * 3.4
			if world.road_distance(vk_p) >= 9.6 and world.height(vk_p) > world.SEA + 2.0:
				var vkh: float = float(world.height(vk_p)) - 0.04
				art.stamp_glb("vending_kiosk", Vector3(vk_p.x, vkh, vk_p.y), Vector3.ONE, Vector3(0.0, syaw, 0.0), 420.0, false)
				s._register_vending(vk_p, vkh, syaw, "海岸自动售货机")


static func build_speed_traps(s) -> void:
	var world = s.world
	var art = s.art
	var total: float = world.track.get_baked_length()
	var names := ["风铃湾海滨直道", "丹枫弯道冲刺", "西湾跨海长桥", "镜海大道极速区", "赤霞海岸发卡弯", "霜冠雪岭冲坡"]
	var offsets := [130.0, 1540.0, 3080.0, 4640.0, 6190.0, 7740.0]
	for i in offsets.size():
		var d := fposmod(offsets[i], total)
		var fr: Dictionary = s._road_frame(d)
		for _adv in 18:
			if world.base_height(fr.p.x, fr.p.y) >= world.SEA + 3.5:
				break
			d = fposmod(d + 45.0, total)
			fr = s._road_frame(d)
		var center_xz: Vector2 = fr.p
		var h: float = world.height(center_xz)
		if h < world.SEA + 1.5:
			continue
		var yaw := atan2(-fr.fwd.x, -fr.fwd.y)
		var gate := Node3D.new()
		gate.position = Vector3(center_xz.x, h, center_xz.y)
		gate.rotation.y = yaw
		var gate_right := Vector2(cos(yaw), -sin(yaw))
		var pyl_h_l: float = float(world.height(center_xz - gate_right * 9.8))
		var pyl_h_r: float = float(world.height(center_xz + gate_right * 9.8))
		var level_pyl_h := maxf(pyl_h_l, pyl_h_r)
		for sx: float in [-1.0, 1.0]:
			var pyl_xz: Vector2 = center_xz + gate_right * (sx * 9.8)
			var pyl_h: float = pyl_h_l if sx < 0.0 else pyl_h_r
			var cam_inst: Node3D = s.SPEED_CAMERA_SCENE.instantiate() as Node3D
			cam_inst.name = "SpeedCameraPro"
			cam_inst.position = Vector3(sx * 9.8, (level_pyl_h - h) - 0.12, 0.0)
			if sx < 0.0:
				cam_inst.rotation.y = PI
			gate.add_child(cam_inst)
			var ped_h := maxf(1.35, (level_pyl_h - pyl_h) + 1.35)
			art.piece(gate, "box", Vector3(sx * 9.8, (level_pyl_h - h) - 0.12 - ped_h * 0.5, 0.0), Vector3(1.18, ped_h, 1.18), "3a4654")
			s._add_collider(pyl_xz, Vector2(0.75, 0.75), yaw, pyl_h - 0.2, (level_pyl_h - pyl_h) + 6.6, "测速龙门柱")
		var avg_crown_y := (level_pyl_h - h) + 6.06
		art.piece(gate, "box", Vector3(0.0, avg_crown_y, 0.0), Vector3(18.2, 0.10, 0.12), "5cf4eb", 1.75)
		art.piece(gate, "box", Vector3(0.0, avg_crown_y + 0.14, 0.0), Vector3(3.4, 0.30, 0.24), "152434")
		art.piece(gate, "box", Vector3(0.0, avg_crown_y + 0.14, 0.13), Vector3(2.9, 0.12, 0.06), "ffdc72", 2.1)
		for mi in gate.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			(mi as MeshInstance3D).visibility_range_end = 320.0
		s.add_child(gate)
		s.speed_traps.append({
			"id": i,
			"name": names[i],
			"xz": center_xz,
			"pos": gate.position,
			"cd": 0.0,
		})


static func prepare_hw_parts(s, scene: PackedScene) -> Array:
	var parts: Array = []
	var tmp := scene.instantiate()
	for mi_n in tmp.find_children("*", "MeshInstance3D", true, false):
		var mi := mi_n as MeshInstance3D
		if not mi or not mi.mesh:
			continue
		var mdup: Mesh = mi.mesh.duplicate() as Mesh
		var tail_surfs: Array[int] = []
		var paint_surfs: Array[int] = []
		for si in mdup.get_surface_count():
			var sm := mdup.surface_get_material(si)
			if sm is StandardMaterial3D:
				var dm := (sm as StandardMaterial3D).duplicate() as StandardMaterial3D
				var sn := dm.resource_name.to_lower()
				if "bodypaint" in sn:
					paint_surfs.append(si)
					mdup.surface_set_material(si, dm)
				elif "glass" in sn and "taillight" not in sn:
					dm.albedo_color = Color(0.05, 0.10, 0.16)
					dm.roughness = 0.08
					dm.metallic = 0.32
					mdup.surface_set_material(si, dm)
				elif "taillight" in sn:
					tail_surfs.append(si)
					mdup.surface_set_material(si, s._hw_tail_cruise_mat)
				elif "headlight" in sn or "projector" in sn or "led" in sn:
					mdup.surface_set_material(si, s._hw_head_mat)
				elif "tire" in sn or "rubber" in sn or "chassis" in sn or "under" in sn or "trim" in sn or "dark" in sn or "black" in sn or dm.albedo_color.get_luminance() < 0.22:
					dm.albedo_color = Color(0.055, 0.06, 0.07)
					dm.roughness = 0.86
					dm.metallic = 0.05
					mdup.surface_set_material(si, dm)
				elif "rim" in sn or "alloy" in sn or "chrome" in sn or "silver" in sn or mi.name.begins_with("Wheel"):
					dm.albedo_color = Color(0.24, 0.27, 0.31)
					dm.metallic = 0.72
					dm.roughness = 0.30
					mdup.surface_set_material(si, dm)
				else:
					mdup.surface_set_material(si, dm)
		parts.append([mi.name, mdup, mi.position, tail_surfs, paint_surfs])
	tmp.free()
	return parts


static func build_highway_traffic(s) -> void:
	var world = s.world
	var art = s.art
	var rng: RandomNumberGenerator = s.rng
	var total: float = world.track.get_baked_length()
	var count := 16
	s._hw_head_mat = StandardMaterial3D.new()
	s._hw_head_mat.albedo_color = Color(0.95, 0.97, 1.0)
	s._hw_head_mat.roughness = 0.12
	s._hw_head_mat.emission_enabled = true
	s._hw_head_mat.emission = Color(0.96, 0.98, 1.0)
	s._hw_head_mat.emission_energy_multiplier = 2.4
	s._hw_tail_cruise_mat = StandardMaterial3D.new()
	s._hw_tail_cruise_mat.albedo_color = Color(0.85, 0.12, 0.08)
	s._hw_tail_cruise_mat.roughness = 0.18
	s._hw_tail_cruise_mat.emission_enabled = true
	s._hw_tail_cruise_mat.emission = Color(1.0, 0.14, 0.06)
	s._hw_tail_cruise_mat.emission_energy_multiplier = 2.0
	s._hw_tail_brake_mat = StandardMaterial3D.new()
	s._hw_tail_brake_mat.albedo_color = Color(1.0, 0.18, 0.10)
	s._hw_tail_brake_mat.roughness = 0.12
	s._hw_tail_brake_mat.emission_enabled = true
	s._hw_tail_brake_mat.emission = Color(1.0, 0.12, 0.05)
	s._hw_tail_brake_mat.emission_energy_multiplier = 5.6
	var coupe_parts := prepare_hw_parts(s, s.SUPERCAR_SCENE)
	var sedan_parts := prepare_hw_parts(s, s.SEDAN_SCENE)
	var suv_parts := prepare_hw_parts(s, s.SUV_SCENE)
	var car_labels := ["星海GT", "赤霞超跑", "碧浪轿跑", "琥珀GT", "午夜巡航车", "珊瑚敞篷车", "翡翠超跑", "流银轿跑"]
	var hw_sedan_paints: Array[String] = ["e4ebf2", "24405c", "7c8c9c", "1e8a74"]
	var hw_suv_paints: Array[String] = ["2a6e64", "d8843c", "3a526a", "c6d2dc"]
	for i in count:
		var car_node := Node3D.new()
		var archetype := i % 4
		var is_taxi := archetype == 0
		var is_sedan := archetype == 1
		var is_suv := archetype == 2
		var paint_hex: String = "f0b828" if is_taxi else (hw_sedan_paints[i % 4] if is_sedan else (hw_suv_paints[i % 4] if is_suv else s.CAR_PAINTS[i % s.CAR_PAINTS.size()]))
		var paint_mat: Material = art.paint(paint_hex, 0.0, "lacquer")
		var tail_refs: Array = []
		var src_parts: Array = sedan_parts if (is_taxi or is_sedan) else (suv_parts if is_suv else coupe_parts)
		for entry in src_parts:
			var part := MeshInstance3D.new()
			part.mesh = entry[1]
			part.position = entry[2]
			if String(entry[0]) == "BodyPaint":
				part.material_override = paint_mat
			else:
				for ps: int in entry[4]:
					part.set_surface_override_material(ps, paint_mat)
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			part.visibility_range_end = 380.0
			car_node.add_child(part)
			for ts: int in entry[3]:
				tail_refs.append([part, ts])
		if is_taxi:
			var ts_inst: Node3D = s.TAXI_SIGN_SCENE.instantiate() as Node3D
			ts_inst.name = "TaxiSignPro"
			ts_inst.position = Vector3(0.0, 1.44, 0.14)
			for mn in ts_inst.find_children("*", "MeshInstance3D", true, false):
				var mi := mn as MeshInstance3D
				if mi:
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
					mi.visibility_range_end = 260.0
			car_node.add_child(ts_inst)
		var sh: MeshInstance3D = art.blob(car_node, Vector2(3.72, 6.48), true)
		sh.position.y = 0.05
		sh.visibility_range_end = 420.0
		s.add_child(car_node)
		var dir_sign := 1.0 if i < 8 else -1.0
		var start_d := fposmod(float(i % 8) * (total / 8.0) + (180.0 if dir_sign > 0 else 440.0), total)
		var fr0: Dictionary = s._road_frame(start_d)
		var p0_xz: Vector2 = fr0.p + fr0.right * (3.05 * dir_sign)
		var h0: float = maxf(float(world.height(p0_xz)), float(world.deck_height(p0_xz, 260.0)))
		car_node.position = Vector3(p0_xz.x, h0 + 0.04, p0_xz.y)
		var f0 := Vector3(fr0.fwd.x * dir_sign, 0.0, fr0.fwd.y * dir_sign).normalized()
		car_node.rotation.y = atan2(-f0.x, -f0.z)
		car_node.reset_physics_interpolation()
		s.highway_cars.append({
			"node": car_node,
			"dist": start_d,
			"dir": dir_sign,
			"lane": 3.05 * dir_sign,
			"base_speed": rng.randf_range(16.0, 23.0),
			"speed": 18.0,
			"paint": paint_hex,
			"label": "环海出租车" if is_taxi else ("海岸通勤轿车" if is_sedan else ("海岸越野SUV" if is_suv else car_labels[i % car_labels.size()])),
			"archetype": "taxi" if is_taxi else ("sedan" if is_sedan else ("suv" if is_suv else "coupe")),
			"stopped_t": 0.0,
			"hidden_t": 0.0,
			"bubble": "",
			"bubble_t": 0.0,
			"braking": false,
			"tail_refs": tail_refs,
		})
