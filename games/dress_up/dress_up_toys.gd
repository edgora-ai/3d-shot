class_name DressUpToys
extends Node3D

## Layer 3 Interactive Toybox & Delight Loop for Starlight Dress-Up
## Provides: Following Blender-Sculpted Toy Pet Companions, 7 Musical Rainbow Piano Tiles,
## Poppable Rainbow Soap Bubbles, Surprise Magic Gift Boxes, Sky Rainbow Hoops,
## and 3 Kid-Friendly Sticker Missions.

const PET_BUNNY_SCENE := preload("res://assets/dress_up/world/meadow_bunny.glb")
const PET_BIRD_SCENE := preload("res://assets/dress_up/world/pastel_bird.glb")
const PET_STAR_SCENE := preload("res://assets/dress_up/world/star_collectible.glb")
const PET_ACC_BOW := preload("res://assets/dress_up/hair_acc/acc_big_bow.glb")
const PET_ACC_CAT := preload("res://assets/dress_up/hair_acc/acc_cat_ears.glb")
const GIFT_BOX_SCENE := preload("res://assets/dress_up/world/gift_box.glb")

var world: DressUpWorld = null
var audio: DressUpAudio = null

var pet_root: Node3D = null
var pet_type := 0 # 0=Cloud Bunny, 1=Star Fairy, 2=Strawberry Kitty
var _pet_variants: Array[Node3D] = []
var _pet_bow_mat: StandardMaterial3D = null
var _pet_pos := Vector3(0.68, 0.25, 0.32)
var _pet_base_yaw := PI - 0.28
var _pet_hop_t := 0.0
var _pet_spin_t := 0.0
var _scale_notes_mask := 0
var scale_clears := 0

var piano_tiles: Array[Dictionary] = []
var bubbles: Array[Dictionary] = []
var gifts: Array[Dictionary] = []
var hoops: Array[Dictionary] = []

var bubbles_popped := 0
var gifts_opened := 0
var hoops_passed := 0
var tiles_stepped := 0
var outfit_changes := 0
var pet_taps := 0
var party_celebrated := false
var rainbow_trail_t := 0.0
var is_dancing := false

var _clock := 0.0
var _trail_acc := 0.0
var _dance_fx_acc := 0.0
var _last_tile_idx := -1
var _rng := RandomNumberGenerator.new()


func build(w: DressUpWorld, aud: DressUpAudio) -> void:
	world = w
	audio = aud
	_rng.seed = 20270777
	_build_pet_companion()
	_build_piano_tiles()
	_build_bubbles()
	_build_gift_boxes()
	_build_sky_hoops()


func _toy_mat(col: Color, rough := 0.40, emit_e := 0.0, alpha := 1.0) -> StandardMaterial3D:
	var is_compat := RenderingServer.get_current_rendering_method() == "gl_compatibility"
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(col.darkened(0.08) if (is_compat and col.get_luminance() > 0.72) else col, alpha)
	m.roughness = maxf(rough, 0.48) if is_compat else rough
	if alpha < 0.99:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if emit_e > 0.0:
		m.emission_enabled = true
		m.emission = m.albedo_color
		m.emission_energy_multiplier = emit_e * (0.45 if is_compat else 1.0)
	return m


func _build_pet_companion() -> void:
	pet_root = Node3D.new()
	pet_root.name = "StarlightPetCompanion"
	add_child(pet_root)

	_pet_bow_mat = _toy_mat(Color("ff5c9c"), 0.36, 0.14)
	var bell_mat := _toy_mat(Color("ffd65a"), 0.20, 0.36)
	var collar_mat := _toy_mat(Color("ff7db3"), 0.42, 0.10)

	# Pet 0: Blender-Sculpted Cloud Bunny + Velvet Finish + Flush Outer Chest Bow & Bell (0 internal spikes!)
	var bunny_wrap := Node3D.new()
	bunny_wrap.name = "PetBunny"
	var bun := PET_BUNNY_SCENE.instantiate() as Node3D
	bun.scale = Vector3.ONE * 0.78
	for bmi_n in bun.find_children("*", "MeshInstance3D", true, false):
		var bmi := bmi_n as MeshInstance3D
		if bmi != null and bmi.mesh != null:
			if "eye" in bmi.name.to_lower():
				continue
			for si in bmi.mesh.get_surface_count():
				var sm := bmi.mesh.surface_get_material(si)
				if sm is StandardMaterial3D:
					var dup := (sm as StandardMaterial3D).duplicate() as StandardMaterial3D
					dup.roughness = maxf(dup.roughness, 0.76)
					dup.metallic = 0.0
					bmi.set_surface_override_material(si, dup)
	bunny_wrap.add_child(bun)
	var bun_bow := PET_ACC_BOW.instantiate() as Node3D
	bun_bow.scale = Vector3.ONE * 0.28
	bun_bow.position = Vector3(0.0, 0.262, -0.188)
	bun_bow.rotation_degrees = Vector3(-12.0, 0.0, 0.0)
	for bmi_n in bun_bow.find_children("*", "MeshInstance3D", true, false):
		var bmi := bmi_n as MeshInstance3D
		if bmi != null and bmi.mesh != null:
			bmi.material_override = _pet_bow_mat
			bmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bunny_wrap.add_child(bun_bow)
	var bb_m := SphereMesh.new()
	bb_m.radius = 0.022; bb_m.height = 0.044; bb_m.radial_segments = 10; bb_m.rings = 8
	var b_bell := MeshInstance3D.new()
	b_bell.mesh = bb_m
	b_bell.material_override = bell_mat
	b_bell.position = Vector3(0.0, 0.232, -0.205)
	b_bell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bunny_wrap.add_child(b_bell)
	pet_root.add_child(bunny_wrap)

	# Pet 1: Blender-Sculpted Pastel Fairy Bird + Chest Bell Charm
	var star_wrap := Node3D.new()
	star_wrap.name = "PetStarFairy"
	var bird := PET_BIRD_SCENE.instantiate() as Node3D
	bird.scale = Vector3.ONE * 1.15
	bird.position = Vector3(0.0, 0.16, 0.0)
	star_wrap.add_child(bird)
	var fstar := PET_STAR_SCENE.instantiate() as Node3D
	fstar.scale = Vector3.ONE * 0.24
	fstar.position = Vector3(0.0, 0.48, 0.02)
	star_wrap.add_child(fstar)
	star_wrap.visible = false
	pet_root.add_child(star_wrap)

	# Pet 2: Strawberry Sakura Kitty-Bunny (Velvet Pink Fur + Cat Ears + Flush Bell)
	var cat_wrap := Node3D.new()
	cat_wrap.name = "PetStrawberryKitty"
	var cbun := PET_BUNNY_SCENE.instantiate() as Node3D
	cbun.scale = Vector3.ONE * 0.74
	for mi_n in cbun.find_children("*", "MeshInstance3D", true, false):
		var mi := mi_n as MeshInstance3D
		if mi != null and mi.mesh != null and ("body" in mi.name.to_lower() or "head" in mi.name.to_lower() or "foot" in mi.name.to_lower()):
			mi.material_override = _toy_mat(Color("ffd0e5"), 0.76, 0.04)
	cat_wrap.add_child(cbun)
	var cears := PET_ACC_CAT.instantiate() as Node3D
	cears.scale = Vector3.ONE * 0.85
	cears.position = Vector3(0.0, 0.52, -0.02)
	cat_wrap.add_child(cears)
	var k_bell := MeshInstance3D.new()
	k_bell.mesh = bb_m
	k_bell.material_override = bell_mat
	k_bell.position = Vector3(0.0, 0.215, -0.218)
	k_bell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cat_wrap.add_child(k_bell)
	cat_wrap.visible = false
	pet_root.add_child(cat_wrap)

	_pet_variants = [bunny_wrap, star_wrap, cat_wrap]
	pet_root.position = _pet_pos
	pet_root.rotation.y = _pet_base_yaw


func set_pet_type(idx: int, silent := false) -> void:
	pet_type = posmod(idx, maxi(1, _pet_variants.size()))
	for i in _pet_variants.size():
		if is_instance_valid(_pet_variants[i]):
			_pet_variants[i].visible = (i == pet_type)
	if not silent:
		trigger_pet_celebrate()


func cast_magic_wave(origin: Vector3) -> int:
	var popped := 0
	for b in bubbles:
		if float(b["respawn_t"]) > 0.0:
			continue
		var bn := b["node"] as MeshInstance3D
		if is_instance_valid(bn) and bn.position.distance_to(origin + Vector3.UP * 0.9) <= 5.5:
			b["respawn_t"] = 10.0
			bn.visible = false
			bubbles_popped += 1
			popped += 1
			if world != null:
				world.spawn_sparkles(bn.position, String(b["col_hex"]), 14, 0.65)
	if popped > 0 and audio != null:
		audio.play("du_bubble", -3.0, 1.18)
	return popped


func sync_pet_palette(palette: Dictionary) -> void:
	if _pet_bow_mat == null:
		return
	var col := Color(String(palette.get("ribbon", "ff5c9c")))
	_pet_bow_mat.albedo_color = col
	_pet_bow_mat.emission = col


func set_dancing(on: bool) -> void:
	is_dancing = on
	_dance_fx_acc = 0.0
	if on:
		trigger_pet_celebrate()


func trigger_pet_hop() -> void:
	_pet_hop_t = 0.55


func trigger_pet_celebrate() -> void:
	_pet_hop_t = 0.65
	_pet_spin_t = 0.75


func _build_piano_tiles() -> void:
	piano_tiles.clear()
	var cols := [
		Color("ff8fb8"), Color("ffb37e"), Color("ffe275"),
		Color("8be6a8"), Color("7ce2f0"), Color("8eb8ff"), Color("c69eff"),
	]
	for i in 7:
		var z := -4.3 - float(i) * 1.15
		var gy := world.height_at(0.0, z) if world != null else 0.0
		var frame := MeshInstance3D.new()
		var fbox := BoxMesh.new()
		fbox.size = Vector3(2.34, 0.08, 0.96)
		frame.mesh = fbox
		frame.material_override = _toy_mat(Color("fff8fc"), 0.28, 0.08)
		frame.position = Vector3(0.0, gy + 0.015, z)
		add_child(frame)
		var tile := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(2.2, 0.12, 0.86)
		tile.mesh = box
		var mat := _toy_mat(cols[i], 0.28, 0.18)
		tile.material_override = mat
		tile.position = Vector3(0.0, gy + 0.06, z)
		add_child(tile)
		piano_tiles.append({
			"node": tile,
			"mat": mat,
			"base_col": cols[i],
			"base_y": gy + 0.06,
			"xz": Vector2(0.0, z),
			"note_idx": i,
			"press_t": 0.0,
		})


func _build_bubbles() -> void:
	bubbles.clear()
	var spots := [
		Vector2(-5.4, -4.8), Vector2(5.4, -4.8),
		Vector2(-5.6, -8.4), Vector2(5.6, -8.4),
		Vector2(-4.4, -15.5), Vector2(4.4, -15.5),
		Vector2(-8.2, -11.4), Vector2(8.2, -11.4),
		Vector2(-3.2, -22.2), Vector2(3.2, -22.2),
	]
	var cols := [Color("ff9ed6"), Color("99ebff"), Color("c8b3ff"), Color("ffe894"), Color("9effd6")]
	var bubble_mats: Array[StandardMaterial3D] = []
	for ci in cols.size():
		bubble_mats.append(_toy_mat(cols[ci], 0.14, 0.22, 0.40))
	for i in spots.size():
		var xz: Vector2 = spots[i]
		var by := (world.height_at(xz.x, xz.y) if world != null else 0.0) + 1.15 + float(i % 2) * 0.42
		var mi := MeshInstance3D.new()
		var sph := SphereMesh.new()
		sph.radius = 0.42
		sph.height = 0.84
		sph.radial_segments = 18
		sph.rings = 12
		mi.mesh = sph
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.material_override = bubble_mats[i % bubble_mats.size()]
		mi.position = Vector3(xz.x, by, xz.y)
		add_child(mi)
		bubbles.append({
			"node": mi,
			"base_pos": Vector3(xz.x, by, xz.y),
			"phase": float(i) * 1.1,
			"respawn_t": 0.0,
			"col_hex": cols[i % cols.size()].to_html(false),
		})


func _build_gift_boxes() -> void:
	gifts.clear()
	var locs := [
		Vector3(3.8, 0.0, -4.6),
		Vector3(-3.8, 0.0, -11.5),
		Vector3(-6.8, 2.85, -21.8),
		Vector3(6.8, 2.85, -21.8),
		Vector3(0.0, 0.0, -28.0),
	]
	var box_cols := [Color("ff8dc4"), Color("9ce8ff"), Color("ffe085"), Color("c7a4ff"), Color("8ef0ca")]
	for i in locs.size():
		var lp: Vector3 = locs[i]
		var gy := lp.y if lp.y > 0.5 else (world.height_at(lp.x, lp.z) if world != null else 0.0)
		var g_root := GIFT_BOX_SCENE.instantiate() as Node3D
		g_root.position = Vector3(lp.x, gy + 0.12, lp.z)
		g_root.scale = Vector3.ONE * 1.05
		for mi_n in g_root.find_children("*", "MeshInstance3D", true, false):
			var mi := mi_n as MeshInstance3D
			if mi != null and "giftbase" in mi.name.to_lower():
				mi.material_override = _toy_mat(box_cols[i], 0.32, 0.14)
		add_child(g_root)

		gifts.append({
			"node": g_root,
			"base_y": gy + 0.12,
			"pos": Vector3(lp.x, gy + 0.44, lp.z),
			"respawn_t": 0.0,
			"phase": float(i) * 1.4,
		})


func _build_sky_hoops() -> void:
	hoops.clear()
	if world == null:
		return
	var r_cols := [Color("ff82be"), Color("ffd85a"), Color("7ce2ff"), Color("b292ff")]
	for i in world.trampolines.size():
		var tr: Dictionary = world.trampolines[i]
		var tc: Vector3 = tr["center"]
		var hp := Vector3(tc.x, tc.y + 3.6, tc.z)
		# Translucent magic updraft halo rings connecting flower trampoline up into the sky hoop!
		for ri in [1.15, 2.25]:
			var air_r := MeshInstance3D.new()
			var am := TorusMesh.new()
			am.outer_radius = 0.85 if ri < 1.5 else 1.08
			am.inner_radius = am.outer_radius - 0.045
			am.rings = 24
			am.ring_segments = 6
			air_r.mesh = am
			air_r.material_override = _toy_mat(r_cols[i % r_cols.size()], 0.20, 0.35, 0.38)
			air_r.position = Vector3(tc.x, tc.y + float(ri), tc.z)
			add_child(air_r)
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.outer_radius = 1.65
		tm.inner_radius = 1.42
		tm.rings = 28
		tm.ring_segments = 10
		ring.mesh = tm
		ring.material_override = _toy_mat(r_cols[i % r_cols.size()], 0.22, 0.52)
		ring.position = hp
		ring.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		add_child(ring)
		hoops.append({
			"node": ring,
			"pos": hp,
			"cooldown": 0.0,
			"phase": float(i) * 1.3,
		})


func sticker_quests() -> Array[Dictionary]:
	return [
		{"id": "style", "label": "换新装扮", "done": outfit_changes >= 1},
		{"id": "music", "label": "琴键/泡泡", "done": (bubbles_popped >= 2 or tiles_stepped >= 3)},
		{"id": "magic", "label": "礼盒/彩虹", "done": (gifts_opened >= 1 or hoops_passed >= 1)},
	]


func completed_quest_count() -> int:
	var c := 0
	for q in sticker_quests():
		if bool(q["done"]):
			c += 1
	return c


func charm_score() -> int:
	var stars := world.collected_star_count() if world != null else 0
	return 88 + outfit_changes * 4 + stars * 3 + bubbles_popped * 2 + gifts_opened * 8 + hoops_passed * 10 + pet_taps * 2


func tick(dt: float, in_wardrobe: bool, player_pos: Vector3, player_yaw: float, grounded: bool, vel_y: float) -> Dictionary:
	var events := {"bubble_pop": false, "gift_open": false, "hoop_pass": false, "party": false, "scale_clear": false}
	_clock += dt
	rainbow_trail_t = maxf(0.0, rainbow_trail_t - dt)
	_pet_hop_t = maxf(0.0, _pet_hop_t - dt)
	_pet_spin_t = maxf(0.0, _pet_spin_t - dt)

	# 1. Update cute Follow Pet Companion (flat inner podium deck, forward facing, smooth spin)
	if is_instance_valid(pet_root):
		if in_wardrobe:
			var goal := Vector3(0.76, DressUpWorld.STAGE_TOP_Y + 0.01, 0.28)
			_pet_pos = _pet_pos.lerp(goal, 1.0 - exp(-dt * 8.0))
			var w_hop := absf(sin(_clock * TAU)) * (0.14 if is_dancing else 0.04)
			var w_sway := sin(_clock * PI) * 0.24 if is_dancing else 0.0
			pet_root.position = _pet_pos + Vector3(0.0, w_hop, 0.0)
			_pet_base_yaw = lerp_angle(_pet_base_yaw, PI - 0.28 + w_sway, 1.0 - exp(-dt * 10.0))
			pet_root.rotation.y = _pet_base_yaw + _pet_spin_t * TAU
		else:
			var side_dir := Vector3(cos(player_yaw), 0.0, -sin(player_yaw))
			var back_dir := Vector3(sin(player_yaw), 0.0, cos(player_yaw))
			var goal := (player_pos + side_dir * 0.72 - back_dir * 0.04) if is_dancing else (player_pos + side_dir * 1.15 + back_dir * 0.84)
			if not is_dancing and absf(goal.x) < 1.50 and goal.z < -3.6 and goal.z > -12.0:
				goal.x = 1.56 if goal.x >= 0.0 else -1.56
			var floor_p := world.floor_height_at(Vector2(goal.x, goal.z), _pet_pos.y + 0.5) if world != null else 0.0
			goal.y = maxf(floor_p + 0.28, player_pos.y + 0.36) if pet_type == 1 else floor_p + 0.01
			_pet_pos = _pet_pos.lerp(goal, 1.0 - exp(-dt * (12.0 if is_dancing else 6.5)))
			var min_sep := 0.68 if is_dancing else 0.98
			var h_delta := Vector2(_pet_pos.x - player_pos.x, _pet_pos.z - player_pos.z)
			var h_dist := h_delta.length()
			if h_dist < min_sep:
				var push_dir := h_delta / h_dist if h_dist > 0.02 else Vector2(side_dir.x, side_dir.z).normalized()
				_pet_pos.x = player_pos.x + push_dir.x * min_sep
				_pet_pos.z = player_pos.z + push_dir.y * min_sep
				if pet_type != 1 and world != null:
					_pet_pos.y = world.floor_height_at(Vector2(_pet_pos.x, _pet_pos.z), _pet_pos.y + 0.5) + 0.01
			if not is_dancing and pet_type != 1 and absf(_pet_pos.x) < 1.42 and _pet_pos.z < -3.7 and _pet_pos.z > -11.9:
				_pet_pos.y = maxf(_pet_pos.y, (world.height_at(_pet_pos.x, _pet_pos.z) if world != null else 0.0) + 0.14)
			var beat_hop := absf(sin(_clock * TAU)) * 0.16 if is_dancing else absf(sin(_clock * 5.2)) * 0.12
			var hop_arc := beat_hop + (sin((_pet_hop_t / 0.65) * PI) * 0.36 if _pet_hop_t > 0.0 else 0.0)
			var sway_y := sin(_clock * PI) * 0.20 if is_dancing else 0.0
			# Hero & Pets both natively face -Z at rotation.y=0 -> align straight to player_yaw!
			var pet_face_yaw := (player_yaw + 0.22) if is_dancing else player_yaw
			pet_root.position = _pet_pos + Vector3(0.0, hop_arc, 0.0)
			_pet_base_yaw = lerp_angle(_pet_base_yaw, pet_face_yaw + sway_y, 1.0 - exp(-dt * 9.0))
			pet_root.rotation.y = _pet_base_yaw + _pet_spin_t * TAU

	if is_dancing and world != null:
		_dance_fx_acc += dt
		if _dance_fx_acc >= 0.45:
			_dance_fx_acc = 0.0
			var d_cols := ["ff82be", "ffd85a", "7ce2ff", "c69eff"]
			world.spawn_sparkles(player_pos + Vector3(sin(_clock * 3.0) * 0.55, 1.35, cos(_clock * 2.5) * 0.45), d_cols[int(_clock * 4.0) % d_cols.size()], 5, 0.55)

	if in_wardrobe:
		return events

	# Rainbow trail sparkles when gift buff is active!
	if rainbow_trail_t > 0.0 and world != null:
		_trail_acc += dt
		if _trail_acc >= 0.08:
			_trail_acc = 0.0
			var r_cols := ["ff82be", "ffd85a", "7ef0c4", "7ce2ff", "c69eff"]
			world.spawn_sparkles(player_pos + Vector3.UP * 0.45, r_cols[int(_clock * 12.0) % r_cols.size()], 2, 0.45)

	# 2. Musical Rainbow Stepping Piano Tiles
	var player_xz := Vector2(player_pos.x, player_pos.z)
	var hit_tile := -1
	for ti in piano_tiles.size():
		var pt: Dictionary = piano_tiles[ti]
		var pn := pt["node"] as MeshInstance3D
		var mat := pt["mat"] as StandardMaterial3D
		var pr := maxf(0.0, float(pt["press_t"]) - dt * 2.2)
		pt["press_t"] = pr
		var d2 := player_xz.distance_to(Vector2(pt["xz"]))
		if grounded and d2 < 1.05:
			hit_tile = ti
			if _last_tile_idx != ti:
				_last_tile_idx = ti
				pt["press_t"] = 1.0
				tiles_stepped += 1
				var n_idx := int(pt["note_idx"])
				_scale_notes_mask |= (1 << n_idx)
				if audio != null:
					audio.play("du_note_%d" % n_idx, -5.0)
				if world != null:
					world.spawn_sparkles(Vector3(player_pos.x, float(pt["base_y"]) + 0.18, Vector2(pt["xz"]).y), Color(pt["base_col"]).to_html(false), 6, 0.55)
				if _scale_notes_mask == 127:
					_scale_notes_mask = 0
					scale_clears += 1
					events["scale_clear"] = true
					trigger_pet_celebrate()
					if audio != null:
						audio.play("du_fanfare", -3.0)
					if world != null:
						world.spawn_sparkles(player_pos + Vector3.UP * 1.1, "ffd85e", 18, 0.9)
		if is_instance_valid(pn):
			pn.position.y = float(pt["base_y"]) - float(pt["press_t"]) * 0.055
		if mat != null:
			var is_c := RenderingServer.get_current_rendering_method() == "gl_compatibility"
			mat.emission_energy_multiplier = (0.18 + float(pt["press_t"]) * 0.95) * (0.45 if is_c else 1.0)
	if hit_tile < 0:
		_last_tile_idx = -1

	# 3. Poppable Rainbow Soap Bubbles
	var hero_center := player_pos + Vector3(0.0, 0.9, 0.0)
	for b in bubbles:
		var bn := b["node"] as MeshInstance3D
		var rt := float(b["respawn_t"])
		if rt > 0.0:
			rt = maxf(0.0, rt - dt)
			b["respawn_t"] = rt
			if rt <= 0.0 and is_instance_valid(bn):
				bn.visible = true
			continue
		if not is_instance_valid(bn):
			continue
		var bp: Vector3 = b["base_pos"]
		var bob := Vector3(sin(_clock * 1.4 + float(b["phase"])) * 0.35, sin(_clock * 2.1 + float(b["phase"])) * 0.28, cos(_clock * 1.2 + float(b["phase"])) * 0.35)
		bn.position = bp + bob
		var pulse := 1.0 + sin(_clock * 3.8 + float(b["phase"])) * 0.06
		bn.scale = Vector3.ONE * pulse
		if hero_center.distance_to(bn.position) < 1.28:
			b["respawn_t"] = 10.0
			bn.visible = false
			bubbles_popped += 1
			events["bubble_pop"] = true
			trigger_pet_hop()
			if audio != null:
				var p_scale := 0.92 + float(bubbles_popped % 8) * 0.075
				audio.play("du_bubble", -4.0, p_scale)
			if world != null:
				world.spawn_sparkles(bn.position, String(b["col_hex"]), 16, 0.65)

	# 4. Surprise Magic Gift Boxes
	for g in gifts:
		var gn := g["node"] as Node3D
		var grt := float(g["respawn_t"])
		if grt > 0.0:
			grt = maxf(0.0, grt - dt)
			g["respawn_t"] = grt
			if grt <= 0.0 and is_instance_valid(gn):
				gn.visible = true
			continue
		if not is_instance_valid(gn):
			continue
		gn.rotation.y += dt * 1.8
		gn.position.y = float(g["base_y"]) + sin(_clock * 2.6 + float(g["phase"])) * 0.14
		if hero_center.distance_to(gn.position) < 1.32:
			g["respawn_t"] = 24.0
			gn.visible = false
			gifts_opened += 1
			rainbow_trail_t = 12.0
			events["gift_open"] = true
			trigger_pet_celebrate()
			if audio != null:
				audio.play("du_gift", -3.0)
			if world != null:
				world.spawn_sparkles(gn.position + Vector3.UP * 0.3, "ffd85e", 22, 0.95)
				world.spawn_sparkles(gn.position + Vector3.UP * 0.3, "ff82be", 16, 0.85)

	# 5. Sky Rainbow Hoops above trampolines
	for h in hoops:
		var hn := h["node"] as Node3D
		var cd := maxf(0.0, float(h["cooldown"]) - dt)
		h["cooldown"] = cd
		if is_instance_valid(hn):
			hn.rotation.y += dt * 1.5
		if cd <= 0.0 and hero_center.distance_to(Vector3(h["pos"])) < 1.95 and absf(vel_y) >= 0.0:
			h["cooldown"] = 3.0
			hoops_passed += 1
			rainbow_trail_t = maxf(rainbow_trail_t, 8.0)
			events["hoop_pass"] = true
			trigger_pet_celebrate()
			if audio != null:
				audio.play("du_rainbow", -3.0)
			if world != null:
				world.spawn_sparkles(Vector3(h["pos"]), "7ce2ff", 24, 1.1)
				world.spawn_sparkles(Vector3(h["pos"]), "ffd85e", 18, 0.95)

	# 6. Auto-trigger grand party once all 3 Sticker Missions finish!
	if not party_celebrated and completed_quest_count() >= 3:
		party_celebrated = true
		events["party"] = true
		trigger_pet_celebrate()
		if audio != null:
			audio.play("du_fanfare", -2.0)
		if world != null:
			world.spawn_sparkles(player_pos + Vector3.UP * 1.4, "ff82be", 24, 1.2)
			world.spawn_sparkles(player_pos + Vector3.UP * 1.6, "ffd85e", 22, 1.1)

	return events
