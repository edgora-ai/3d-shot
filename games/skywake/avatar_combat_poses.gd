class_name AvatarCombatPoses
extends RefCounted
## Layer 3 Extracted Hero Gear Assembly & Martial-Arts Combo Choreography.
## Extracted from avatar.gd to keep every runtime script strictly <= 1,200 LOC.


static func smooth3(t: float) -> float:
	var c := clampf(t, 0.0, 1.0)
	return c * c * (3.0 - 2.0 * c)


static func ease_out_cubic(t: float) -> float:
	var c := clampf(t, 0.0, 1.0)
	return 1.0 - pow(1.0 - c, 3.0)


static func strip_static_bow_extras(bow_root: Node) -> void:
	# Remove static baked unbent bowstring & floating trim rod from bow_composite.glb so live bending V-string & nocked arrow take over cleanly!
	for n in bow_root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if not mi or not mi.mesh:
			continue
		var src := mi.mesh
		var rebuilt := ArrayMesh.new()
		for s in src.get_surface_count():
			var mat := src.surface_get_material(s)
			var arrays := src.surface_get_arrays(s)
			if arrays.is_empty():
				continue
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] if arrays[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
			var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] if arrays[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var sn := mat.resource_name.to_lower() if mat else ""
			if not ("glow" in sn or "trim" in sn or "ceramic" in sn):
				rebuilt.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
				rebuilt.surface_set_material(rebuilt.get_surface_count() - 1, mat)
				continue
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var tri_count := indices.size() / 3 if not indices.is_empty() else verts.size() / 3
			var kept := 0
			for t in tri_count:
				var i0 := indices[t * 3] if not indices.is_empty() else t * 3
				var i1 := indices[t * 3 + 1] if not indices.is_empty() else t * 3 + 1
				var i2 := indices[t * 3 + 2] if not indices.is_empty() else t * 3 + 2
				var v0 := verts[i0]
				var v1 := verts[i1]
				var v2 := verts[i2]
				if v0.z > 0.09 or v1.z > 0.09 or v2.z > 0.09:
					continue
				if v0.z < -0.145 or v1.z < -0.145 or v2.z < -0.145:
					continue
				for idx_v in [i0, i1, i2]:
					if idx_v < norms.size():
						st.set_normal(norms[idx_v])
					if idx_v < uvs.size():
						st.set_uv(uvs[idx_v])
					st.add_vertex(verts[idx_v])
				kept += 1
			if kept > 0:
				var surf_idx := rebuilt.get_surface_count()
				st.commit(rebuilt)
				rebuilt.surface_set_material(surf_idx, mat)
		if rebuilt.get_surface_count() > 0:
			mi.mesh = rebuilt


static func make_gear(av: Node3D) -> void:
	const WEAPON_SCALE := [0.88, 0.62, 1.12, 0.66, 0.70, 0.64, 0.58, 0.96]
	for i in av.NAMES.size():
		var item: Node3D = av.art.node(av.hand)
		item.name = av.NAMES[i]
		if i != 2:
			var model: Node3D = av.WEAPON_SCENES[i].instantiate()
			if WEAPON_SCALE[i] != 1.0:
				model.scale = Vector3.ONE * WEAPON_SCALE[i]
			if i == 1:
				strip_static_bow_extras(model)
			av._apply_weapon_finish(model)
			item.add_child(model)
		av.gear.append(item)
	# Dynamic 2-segment luminous bowstring that genuinely bends back to the heroine's right drawing hand!
	av.bow_str_top = av.art.piece(av.gear[1], "tube", Vector3(0.0, 0.252, 0.050), Vector3(0.008, 0.504, 0.008), "e6fbff", 3.2)
	av.bow_str_top.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	av.bow_str_bot = av.art.piece(av.gear[1], "tube", Vector3(0.0, -0.252, 0.050), Vector3(0.008, 0.504, 0.008), "e6fbff", 3.2)
	av.bow_str_bot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Slot 2 (惊雷拳): Mount high-poly kinetic exo-gauntlets sized 1.12x to fully enclose clenched fists & thumbs!
	for i in 2:
		var fist: Node3D = av.art.node(av.elbows[i], Vector3(0, -.302, 0))
		fist.name = "Fist"
		var model: Node3D = av.WEAPON_SCENES[2].instantiate()
		model.scale = Vector3(-1.12 if i == 0 else 1.12, 1.12, 1.12)
		av._apply_weapon_finish(model)
		fist.add_child(model)
	av.bow_glow = av.art.piece(av.hand, "gem", Vector3(0., 0.0, -0.58), Vector3(0.028, 0.028, 0.085), "ffda62", 3.8, Vector3.ZERO)
	av.bow_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	av.bow_glow.visible = false
	av.bow_arrow = av.art.piece(av.hand, "tube", Vector3(0., 0.0, -0.22), Vector3(0.014, 0.72, 0.014), "ffe488", 2.8, Vector3(PI * 0.5, 0., 0.))
	av.bow_arrow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	av.bow_arrow.visible = false
	av.tier2_aura = av.art.piece(av.hand, "ring", Vector3(0., 0.02, -0.14), Vector3(0.14, 0.06, 0.14), "ffe278", 3.0, Vector3(PI * 0.5, 0., 0.))
	av.tier2_aura.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	av.tier2_aura.visible = false
	av.surf_board = av.SURF_GLB.instantiate() as Node3D
	av.surf_board.name = "WindShieldSurf"
	av.surf_board.position = Vector3(0.0, 0.03, 0.0)
	for sn in av.surf_board.find_children("*", "MeshInstance3D", true, false):
		var smi := sn as MeshInstance3D
		if smi:
			smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	av.add_child(av.surf_board)
	av.surf_board.visible = false

	av.blade_trail_mesh = ArrayMesh.new()
	av.blade_trail_mi = MeshInstance3D.new()
	av.blade_trail_mi.name = "BladeLiveTrail"
	av.blade_trail_mi.mesh = av.blade_trail_mesh
	av.blade_trail_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tr_mat := StandardMaterial3D.new()
	tr_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tr_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tr_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	tr_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	tr_mat.vertex_color_use_as_albedo = true
	tr_mat.albedo_color = Color(0.55, 0.98, 1.0, 0.56)
	av.blade_trail_mi.material_override = tr_mat
	av.blade_trail_mi.top_level = true
	av.add_child(av.blade_trail_mi)


static func align_tier2_aura(av: Node3D, pulse := 1.0, spin := 0.0) -> void:
	if not av.tier2_aura:
		return
	var sel: int = int(av.selected)
	if sel == 0:
		av.tier2_aura.position = Vector3(0.0, 0.165, 0.0)
		av.tier2_aura.rotation = Vector3(0.0, spin, 0.0)
		av.tier2_aura.scale = Vector3(0.068 * pulse, 0.018, 0.068 * pulse)
	elif sel == 1:
		av.tier2_aura.position = Vector3(0.0, 0.0, -0.025)
		av.tier2_aura.rotation = Vector3(PI * 0.5, 0.0, spin)
		av.tier2_aura.scale = Vector3(0.072 * pulse, 0.024, 0.072 * pulse)
	elif sel == av.ORBIT:
		var ob_p: Vector3 = av.gear[av.ORBIT].position if av.gear.size() > av.ORBIT else Vector3.ZERO
		av.tier2_aura.position = ob_p
		av.tier2_aura.rotation = Vector3(PI * 0.5, 0.0, spin)
		av.tier2_aura.scale = Vector3(0.11 * pulse, 0.028, 0.11 * pulse)
	elif sel == av.BELL:
		av.tier2_aura.position = Vector3(0.0, -0.18, 0.0)
		av.tier2_aura.rotation = Vector3(0.0, spin, 0.0)
		av.tier2_aura.scale = Vector3(0.11 * pulse, 0.028, 0.11 * pulse)
	else:
		var bz := -0.34 if sel == 3 else (-0.34 if sel == 4 else -0.44)
		var by := 0.066 if sel == 3 else (0.074 if sel == 4 else 0.094)
		var br := 0.058 if sel == 3 else (0.086 if sel == 4 else 0.078)
		av.tier2_aura.position = Vector3(0.0, by, bz)
		av.tier2_aura.rotation = Vector3(PI * 0.5, 0.0, spin)
		av.tier2_aura.scale = Vector3(br * pulse, 0.018, br * pulse)


static func sample_blade_combo(c: int, p: float) -> Dictionary:
	# Causal 3-hit martial arts blade choreography with continuous flow between Hit 0 -> Hit 1 -> Hit 2!
	var k_win := 0.0
	var k_hit := 0.0
	var k_rec := 0.0
	if c == 0:
		if p < 0.13:
			k_win = smooth3(p / 0.13)
			return {
				"hips_rot": Vector3(-0.08, lerpf(-0.22, -0.52, k_win), 0.06 * k_win),
				"chest_rot": Vector3(-0.10, lerpf(-0.16, -0.46, k_win), -0.06 * k_win),
				"arm_r": Vector3(0.24, -0.18, 0.36).lerp(Vector3(0.18, -0.52, 1.16), k_win),
				"elb_r": lerpf(0.68, 0.48, k_win),
				"arm_l": Vector3(0.32, 0.16, -0.26).lerp(Vector3(0.76, 0.34, -0.36), k_win),
				"elb_l": lerpf(0.82, 0.96, k_win),
				"hand_r": Vector3(-0.36 * k_win, 0.0, -0.26 * k_win),
				"blade_rot": Vector3(-1.32, 0.0, -0.18).lerp(Vector3(-1.12, -0.25, -0.35), k_win),
				"hip_drop": 0.09 + 0.05 * k_win, "two_hand": 0.0,
				"foot_l": Vector2(-0.22, -0.28), "foot_r": Vector2(0.24, 0.26),
			}
		elif p < 0.44:
			k_hit = ease_out_cubic((p - 0.13) / 0.31)
			return {
				"hips_rot": Vector3(lerpf(-0.08, -0.16, k_hit), lerpf(-0.52, 0.46, k_hit), lerpf(0.06, -0.08, k_hit)),
				"chest_rot": Vector3(lerpf(-0.10, -0.18, k_hit), lerpf(-0.46, 0.60, k_hit), lerpf(-0.06, 0.10, k_hit)),
				"arm_r": Vector3(0.18, -0.52, 1.16).lerp(Vector3(1.12, 0.48, -0.78), k_hit),
				"elb_r": lerpf(0.48, 0.20, k_hit),
				"arm_l": Vector3(0.76, 0.34, -0.36).lerp(Vector3(-0.48, -0.28, -0.56), k_hit),
				"elb_l": lerpf(0.96, 0.74, k_hit),
				"hand_r": Vector3(lerpf(-0.36, 0.42, k_hit), 0.0, lerpf(-0.26, 0.38, k_hit)),
				"blade_rot": Vector3(-1.12, -0.25, -0.35).lerp(Vector3(-1.38, 0.15, -0.10), k_hit),
				"hip_drop": lerpf(0.14, 0.14, k_hit), "two_hand": 0.0,
				"foot_l": Vector2(-0.24, -0.38), "foot_r": Vector2(0.24, 0.30),
			}
		else:
			k_rec = smooth3((p - 0.44) / 0.56)
			var hold := clampf((p - 0.44) / 0.22, 0.0, 1.0)
			var back := smooth3(clampf((p - 0.68) / 0.32, 0.0, 1.0))
			return {
				"hips_rot": Vector3(-0.16, 0.46 + 0.05 * hold, -0.08).lerp(Vector3(-0.08, -0.22, 0.0), back),
				"chest_rot": Vector3(-0.18, 0.60 + 0.06 * hold, 0.10).lerp(Vector3(-0.10, -0.16, 0.0), back),
				"arm_r": Vector3(1.12, 0.48, -0.78).lerp(Vector3(0.24, -0.18, 0.36), back),
				"elb_r": lerpf(0.20, 0.68, back),
				"arm_l": Vector3(-0.48, -0.28, -0.56).lerp(Vector3(0.32, 0.16, -0.26), back),
				"elb_l": lerpf(0.74, 0.82, back),
				"hand_r": Vector3(lerpf(0.42, 0.0, back), 0.0, lerpf(0.38, 0.0, back)),
				"blade_rot": Vector3(-1.38, 0.15, -0.10).lerp(Vector3(-1.32, 0.0, -0.18), back),
				"hip_drop": lerpf(0.14, 0.09, k_rec), "two_hand": 0.0,
				"foot_l": Vector2(-0.24, -0.38).lerp(Vector2(-0.20, -0.26), back),
				"foot_r": Vector2(0.24, 0.30).lerp(Vector2(0.22, 0.24), back),
			}
	elif c == 1:
		if p < 0.18:
			k_win = smooth3(p / 0.18)
			return {
				"hips_rot": Vector3(-0.14, lerpf(0.36, 0.50, k_win), -0.08),
				"chest_rot": Vector3(-0.18, lerpf(0.48, 0.58, k_win), 0.10),
				"arm_r": Vector3(0.92, 0.42, -0.72).lerp(Vector3(0.62, 0.48, -0.82), k_win),
				"elb_r": lerpf(0.34, 0.56, k_win),
				"arm_l": Vector3(-0.36, -0.22, -0.48),
				"elb_l": 0.78,
				"hand_r": Vector3(lerpf(0.32, -0.44, k_win), 0.0, lerpf(0.28, -0.34, k_win)),
				"blade_rot": Vector3(-1.42, 0.32, 0.44),
				"hip_drop": 0.14, "two_hand": 0.0,
				"foot_l": Vector2(-0.22, -0.18), "foot_r": Vector2(0.22, 0.14),
			}
		elif p < 0.50:
			k_hit = ease_out_cubic((p - 0.18) / 0.32)
			return {
				"hips_rot": Vector3(lerpf(-0.14, -0.04, k_hit), lerpf(0.50, -0.42, k_hit), lerpf(-0.08, 0.08, k_hit)),
				"chest_rot": Vector3(lerpf(-0.18, 0.08, k_hit), lerpf(0.58, -0.54, k_hit), lerpf(0.10, -0.10, k_hit)),
				"arm_r": Vector3(0.62, 0.48, -0.82).lerp(Vector3(2.04, -0.36, 0.74), k_hit),
				"elb_r": lerpf(0.56, 0.22, k_hit),
				"arm_l": Vector3(-0.36, -0.22, -0.48).lerp(Vector3(0.28, 0.14, -0.64), k_hit),
				"elb_l": lerpf(0.78, 0.92, k_hit),
				"hand_r": Vector3(lerpf(-0.44, 0.22, k_hit), 0.0, lerpf(-0.34, 0.24, k_hit)),
				"blade_rot": Vector3(-1.42, 0.32, 0.44).lerp(Vector3(-1.18, -0.32, -0.28), k_hit),
				"hip_drop": lerpf(0.14, 0.10, k_hit), "two_hand": 0.0,
				"foot_l": Vector2(-0.24, 0.28), "foot_r": Vector2(0.24, -0.38),
			}
		else:
			var back := smooth3(clampf((p - 0.72) / 0.28, 0.0, 1.0))
			return {
				"hips_rot": Vector3(-0.04, -0.42, 0.08).lerp(Vector3(-0.08, -0.22, 0.0), back),
				"chest_rot": Vector3(0.08, -0.54, -0.10).lerp(Vector3(-0.10, -0.16, 0.0), back),
				"arm_r": Vector3(2.04, -0.36, 0.74).lerp(Vector3(0.24, -0.18, 0.36), back),
				"elb_r": lerpf(0.22, 0.68, back),
				"arm_l": Vector3(0.28, 0.14, -0.64).lerp(Vector3(0.32, 0.16, -0.26), back),
				"elb_l": lerpf(0.92, 0.82, back),
				"hand_r": Vector3(lerpf(0.22, 0.0, back), 0.0, 0.0),
				"blade_rot": Vector3(-1.18, -0.32, -0.28).lerp(Vector3(-1.32, 0.0, -0.18), back),
				"hip_drop": lerpf(0.10, 0.09, back), "two_hand": 0.0,
				"foot_l": Vector2(-0.24, 0.28).lerp(Vector2(-0.20, -0.26), back),
				"foot_r": Vector2(0.24, -0.38).lerp(Vector2(0.22, 0.24), back),
			}
	else:
		if p < 0.26:
			k_win = smooth3(p / 0.26)
			return {
				"hips_rot": Vector3(lerpf(-0.02, 0.08, k_win), lerpf(-0.34, -0.14, k_win), 0.04 * (1. - k_win)),
				"chest_rot": Vector3(lerpf(0.06, 0.18, k_win), lerpf(-0.44, -0.12, k_win), -0.06 * (1. - k_win)),
				"arm_r": Vector3(1.94, -0.18, 0.42).lerp(Vector3(2.02, 0.12, -0.06), k_win),
				"elb_r": lerpf(0.32, 0.58, k_win),
				"arm_l": Vector3(2.15, 0.16, 0.18),
				"elb_l": 0.62,
				"hand_r": Vector3(0.0, 0.0, 0.0),
				"blade_rot": Vector3(-1.22, -0.24, -0.22).lerp(Vector3(0.20, 0.0, -1.25), k_win),
				"hip_drop": lerpf(0.08, -0.02, k_win), "two_hand": k_win,
				"foot_l": Vector2(-0.22, -0.20), "foot_r": Vector2(0.22, 0.20),
			}
		elif p < 0.54:
			k_hit = ease_out_cubic((p - 0.26) / 0.28)
			return {
				"hips_rot": Vector3(lerpf(0.08, -0.28, k_hit), lerpf(-0.14, 0.38, k_hit), lerpf(0.0, -0.08, k_hit)),
				"chest_rot": Vector3(lerpf(0.18, -0.36, k_hit), lerpf(-0.12, 0.48, k_hit), lerpf(0.0, 0.08, k_hit)),
				"arm_r": Vector3(2.02, 0.12, -0.06).lerp(Vector3(0.38, 0.30, -0.46), k_hit),
				"elb_r": lerpf(0.58, 0.18, k_hit),
				"arm_l": Vector3(2.15, 0.16, 0.18).lerp(Vector3(0.46, 0.26, 0.32), k_hit),
				"elb_l": lerpf(0.62, 0.42, k_hit),
				"hand_r": Vector3(0.18 * k_hit, 0.0, 0.0),
				"blade_rot": Vector3(0.20, 0.0, -1.25).lerp(Vector3(-0.82, 0.14, -0.52), k_hit),
				"hip_drop": lerpf(-0.02, 0.22, k_hit), "two_hand": 1.0,
				"foot_l": Vector2(-0.26, -0.46), "foot_r": Vector2(0.26, 0.38),
			}
		else:
			var back := smooth3(clampf((p - 0.74) / 0.26, 0.0, 1.0))
			return {
				"hips_rot": Vector3(-0.28, 0.38, -0.08).lerp(Vector3(-0.08, -0.22, 0.0), back),
				"chest_rot": Vector3(-0.36, 0.48, 0.08).lerp(Vector3(-0.10, -0.16, 0.0), back),
				"arm_r": Vector3(0.38, 0.30, -0.46).lerp(Vector3(0.24, -0.18, 0.36), back),
				"elb_r": lerpf(0.18, 0.68, back),
				"arm_l": Vector3(0.46, 0.26, 0.32).lerp(Vector3(0.32, 0.16, -0.26), back),
				"elb_l": lerpf(0.42, 0.82, back),
				"hand_r": Vector3(lerpf(0.18, 0.0, back), 0.0, 0.0),
				"blade_rot": Vector3(-0.82, 0.14, -0.52).lerp(Vector3(-1.32, 0.0, -0.18), back),
				"hip_drop": lerpf(0.22, 0.09, back), "two_hand": 1.0 - back,
				"foot_l": Vector2(-0.26, -0.46).lerp(Vector2(-0.20, -0.26), back),
				"foot_r": Vector2(0.26, 0.38).lerp(Vector2(0.22, 0.24), back),
			}


static func sample_gauntlet_combo(c: int, p: float) -> Dictionary:
	# Authentic orthodox boxing/martial-arts 3-hit combo: Left Jab -> Power Right Cross -> Rising Uppercut!
	var snap := 0.0
	var back := 0.0
	if p < 0.18:
		snap = -0.28 * smooth3(p / 0.18)
	elif p < 0.46:
		snap = lerpf(-0.28, 1.0, ease_out_cubic((p - 0.18) / 0.28))
	else:
		back = smooth3(clampf((p - 0.64) / 0.36, 0.0, 1.0))
		snap = 1.0 - back
	var s_pos := maxf(0.0, snap)
	var guard_l := Vector3(0.92, 0.36, 0.22)
	var guard_r := Vector3(0.92, -0.36, -0.22)
	if c == 0:
		return {
			"hips_rot": Vector3(-0.10 - 0.06 * s_pos, -0.34 - 0.24 * snap, 0.05 * s_pos),
			"chest_rot": Vector3(-0.14 - 0.08 * s_pos, -0.22 - 0.38 * snap, -0.05 * s_pos),
			"arm_l": guard_l.lerp(Vector3(1.52, 0.12, 0.14), s_pos),
			"elb_l": lerpf(2.04, 0.14, s_pos),
			"arm_r": guard_r + Vector3(-0.08 * s_pos, 0.0, 0.0),
			"elb_r": 2.12,
			"hip_drop": 0.11 + 0.04 * s_pos,
			"foot_l": Vector2(-0.18, -0.32 - 0.08 * s_pos), "foot_r": Vector2(0.22, 0.26),
		}
	elif c == 1:
		return {
			"hips_rot": Vector3(-0.10 - 0.08 * s_pos, lerpf(-0.34, 0.38, s_pos), -0.07 * s_pos),
			"chest_rot": Vector3(-0.14 - 0.10 * s_pos, lerpf(-0.22, 0.56, s_pos), 0.08 * s_pos),
			"arm_r": guard_r.lerp(Vector3(1.56, -0.10, -0.18), s_pos),
			"elb_r": lerpf(2.06, 0.12, s_pos),
			"arm_l": guard_l + Vector3(-0.10 * s_pos, 0.06 * s_pos, 0.04 * s_pos),
			"elb_l": 2.14,
			"hip_drop": 0.11 + 0.06 * s_pos,
			"foot_l": Vector2(-0.20, -0.34), "foot_r": Vector2(0.22, 0.30),
		}
	else:
		var dip := smooth3(clampf(p / 0.24, 0.0, 1.0)) * (1.0 - smooth3(clampf((p - 0.24) / 0.22, 0.0, 1.0)))
		var rise_u := ease_out_cubic(clampf((p - 0.22) / 0.28, 0.0, 1.0)) * (1.0 - back)
		var load_arm := guard_r.lerp(Vector3(0.22, -0.22, 0.26), dip)
		return {
			"hips_rot": Vector3(-0.22 * dip + 0.06 * rise_u, -0.44 * dip + 0.42 * rise_u, 0.10 * dip - 0.08 * rise_u),
			"chest_rot": Vector3(-0.26 * dip + 0.16 * rise_u, -0.36 * dip + 0.50 * rise_u, -0.08 * dip + 0.08 * rise_u),
			"arm_r": load_arm.lerp(Vector3(2.14, -0.14, -0.18), rise_u),
			"elb_r": lerpf(lerpf(2.06, 1.88, dip), 0.88, rise_u),
			"arm_l": guard_l.lerp(Vector3(0.56, 0.28, -0.32), rise_u),
			"elb_l": lerpf(2.08, 1.62, rise_u),
			"hip_drop": 0.11 + 0.13 * dip - 0.08 * rise_u,
			"foot_l": Vector2(-0.20, -0.36), "foot_r": Vector2(0.22, 0.32),
		}
