extends Node3D

# ==============================================================================
# 《风屿暗潮 · SKYWAKE CHRONICLES》
# GTA-Style Lived-In Open World, Coastal Highway Traffic, 5-Chapter Narrative,
# Encrypted Field Terminals, Waterfront Cafés & In-Car FM Radio System.
# ==============================================================================

const SUPERCAR_SCENE = preload("res://assets/vehicles/supercar.glb")
const YACHT_SCENE = preload("res://assets/world/yacht_cruiser.glb")
const SKIFF_SCENE = preload("res://assets/world/fishing_boat.glb")
const NPC_SCENES = [
	preload("res://assets/chars/npc_barista.glb"),
	preload("res://assets/chars/npc_mechanic.glb"),
	preload("res://assets/chars/npc_captain.glb"),
	preload("res://assets/chars/npc_dj.glb"),
]

const RADIO_STATIONS = [
	{"freq": "FM 98.4", "name": "风铃海岸 Lo-Fi", "accent": "6ef4e8", "tagline": "海风轻浪 · 午后手冲爵士与电钢琴"},
	{"freq": "FM 104.2", "name": "镜海夜航 Synth", "accent": "ffbe62", "tagline": "环海高速合成器浪潮 · 霓虹午夜专列"},
	{"freq": "FM 88.8", "name": "太平洋气象与路况", "accent": "9ae0ff", "tagline": "风屿实况播报 · 气象台加密快讯"},
	{"freq": "OFF", "name": "关闭车载电台", "accent": "96a8b4", "tagline": "静听引擎声浪与太平洋海风"},
]

const CHAPTERS = [
	{"tag": "序章 · PROLOGUE", "title": "海风与失联频率", "goal": "前往风铃湾咖啡亭接入黑匣子，或点亮风铃坡风塔"},
	{"tag": "第一章 · CHAPTER I", "title": "环海追频", "goal": "驾驶赤隼沿环海公路前往丹枫渡，追踪异常残响"},
	{"tag": "第二章 · CHAPTER II", "title": "丹枫暗盒", "goal": "解密丹枫旧港黑匣子或镜海游艇港终端，查明轨道环真相"},
	{"tag": "第三章 · CHAPTER III", "title": "镜海迷雾与雪岭回响", "goal": "巡礼镜海都会与霜冠雪岭，唤醒余下风塔共鸣"},
	{"tag": "终章 · FINALE", "title": "苍穹唤醒协议", "goal": "全塔共鸣就绪 · 登上垂星圣殿完成苍穹同步"},
]

const CAR_PAINTS = ["e8eef4", "d9342a", "1894a6", "d8a846", "223856", "e06c48", "1e9e74", "7c8c9c"]

var world: Node3D
var art
var time := 0.0
var rng := RandomNumberGenerator.new()

# Living Highway Traffic (16 vehicles cruising the full 8.97km coastal loop in 2 lanes!)
var highway_cars: Array[Dictionary] = []
var boats: Array[Dictionary] = []
var story_npcs: Array[Dictionary] = []
var terminals: Array[Dictionary] = []
var cafes: Array[Dictionary] = []
var vending_kiosks: Array[Dictionary] = []
var prop_colliders: Array[Dictionary] = []
var speed_traps: Array[Dictionary] = []
var world_lights: Array[OmniLight3D] = []

const DRIVER_BUMP_LINES = [
	"喂！！看路啊！！",
	"刚打完蜡的新车！！赔钱！！",
	"哇靠追尾了！！慢点开啊！！",
	"大佬别撞啊，我这就刹车！！",
	"哎哟我的保险杠！！",
]

# GTA-Style Narrative State, Comms Subtitle Queue & Chapter Banner
var chapter := 0
var intro_fired := false
var play_elapsed := 0.0
var comms_queue: Array[Dictionary] = []
var active_line: Dictionary = {}
var line_timer := 0.0
var line_duration := 0.0

var banner_tag := ""
var banner_title := ""
var banner_sub := ""
var banner_timer := 0.0
var banner_total := 4.4

# Dynamic World Reactive Triggers (fire once for organic GTA immersion!)
var seen_flags := {}
var last_biome := ""
var high_speed_cd := 0.0

# In-Car FM Radio State (X key while driving!)
var radio_index := 3  # default OFF until player enters car or presses X
var radio_toast_timer := 0.0
var radio_dj_timer := 14.0
var radio_chord_timer := 0.0
var radio_step := 0
var _was_driving := false


func setup(island_ref: Node3D):
	world = island_ref
	art = world.art
	name = "SkywakeStoryWorld"
	rng.seed = 909421
	prop_colliders.clear()
	vending_kiosks.clear()
	_build_lived_in_vignettes()
	_build_highway_landmarks()
	_build_speed_traps()
	_build_highway_traffic()


func _add_collider(xz: Vector2, half: Vector2, yaw: float, base_y: float, height_m: float, label := ""):
	prop_colliders.append({
		"xz": xz, "half": half, "yaw": yaw,
		"base_y": base_y, "top_y": base_y + height_m,
		"bound": half.length(), "label": label,
	})


func _register_vending(xz: Vector2, y: float, yaw: float, place_name := "风屿自动售货机"):
	vending_kiosks.append({"name": place_name, "pos": Vector3(xz.x, y, xz.y), "xz": xz})
	_add_collider(xz, Vector2(0.92, 0.72), yaw, y - 0.15, 2.35, place_name)


func _road_frame(dist: float) -> Dictionary:
	var total: float = world.track.get_baked_length()
	var d0 := fposmod(dist, total)
	var d1 := fposmod(dist + 5.0, total)
	var p: Vector2 = world.track.sample_baked(d0)
	var q: Vector2 = world.track.sample_baked(d1)
	var fwd := (q - p).normalized()
	var right := Vector2(fwd.y, -fwd.x)
	return {"p": p, "fwd": fwd, "right": right}


func _snap_road_side(dist: float, side_sign: float, offset_m: float, max_tries := 10) -> Dictionary:
	var total: float = world.track.get_baked_length()
	for t in max_tries:
		var fr := _road_frame(dist + float(t) * 14.0)
		var spot: Vector2 = fr.p + fr.right * (side_sign * offset_m)
		if world.road_distance(spot) < 9.5:
			continue
		var h: float = world.height(spot)
		if h < world.SEA + 2.2:
			continue
		var n: Vector3 = world.slope(spot)
		if n.y < 0.78:
			continue
		var face: Vector2 = (-fr.right * side_sign).normalized()
		return {"ok": true, "p": spot, "pos": Vector3(spot.x, h, spot.y), "yaw": atan2(-face.x, -face.y), "fwd": fr.fwd, "right": fr.right}
	return {"ok": false}


func _find_shoreline(origin: Vector2, dir: Vector2, max_steps := 180) -> Dictionary:
	var d := dir.normalized()
	for i in range(2, max_steps):
		var p := origin + d * (float(i) * 3.0)
		var h: float = world.height(p)
		if h <= world.SEA + 0.65 and h >= world.SEA - 0.85:
			var deep_p := p + d * 18.0
			if world.height(deep_p) < world.SEA - 0.35:
				return {"ok": true, "p": p, "dir": d, "yaw": atan2(-d.x, -d.y)}
	return {"ok": false}


func _add_warm_light(pos: Vector3, col: Color, energy := 1.65, dist := 18.0):
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = col
	l.light_energy = energy
	l.omni_range = dist
	l.omni_attenuation = 1.4
	l.shadow_enabled = false
	add_child(l)
	world_lights.append(l)


func _landscape_hub(center_xz: Vector2, inner_r: float, outer_r: float, count := 14, include_shore_rocks := false, avoid_pts: Array = []):
	# Organically frame coastal hubs with real Poly Haven mossy boulders, ferns, calathea & sunlit shrubs
	# Strictly clear of highway AND every patio table, kiosk, terminal, café, or NPC footprint!
	for i in count:
		var ang := float(i) * (TAU / float(count)) + rng.randf_range(-0.22, 0.22)
		var rad := rng.randf_range(inner_r, outer_r)
		var p := center_xz + Vector2(cos(ang), sin(ang)) * rad
		if world.road_distance(p) < 9.8:
			continue
		var blocked := false
		for ap in avoid_pts:
			if p.distance_to(ap as Vector2) < 4.2:
				blocked = true
				break
		if blocked:
			continue
		var h: float = world.height(p)
		if h < world.SEA + 0.35:
			continue
		var yaw := rng.randf() * TAU
		var kind := i % 5
		if world.map_id == 1: # Desert: weathered boulders only (no rainforest ferns!)
			if kind in [0, 4]:
				art.stamp_glb("boulder", Vector3(p.x, h - 0.38, p.y), Vector3.ONE * rng.randf_range(0.95, 1.75), Vector3(0.0, yaw, 0.0), 480.0, false)
		elif world.map_id == 2: # Frost: alpine boulders & snow pines (no tropical foliage!)
			if kind in [0, 4]:
				art.stamp_glb("boulder", Vector3(p.x, h - 0.38, p.y), Vector3.ONE * rng.randf_range(0.95, 1.75), Vector3(0.0, yaw, 0.0), 480.0, false)
		elif kind == 0:
			art.stamp_glb("rock_moss", Vector3(p.x, h - 0.34, p.y), Vector3.ONE * rng.randf_range(1.05, 1.85), Vector3(0.0, yaw, 0.0), 520.0, false)
		elif kind == 1:
			art.stamp_glb("fern", Vector3(p.x, h - 0.06, p.y), Vector3.ONE * rng.randf_range(0.55, 0.92), Vector3(0.0, yaw, 0.0), 280.0, false)
		elif kind == 2:
			art.stamp_glb("tropical_plant", Vector3(p.x, h - 0.06, p.y), Vector3.ONE * rng.randf_range(0.38, 0.64), Vector3(0.0, yaw, 0.0), 260.0, false)
		elif kind == 3:
			art.stamp_glb("shrub_a" if i % 2 == 0 else "shrub_b", Vector3(p.x, h - 0.08, p.y), Vector3.ONE * rng.randf_range(1.05, 1.85), Vector3(0.0, yaw, 0.0), 280.0, false)
		else:
			art.stamp_glb("boulder", Vector3(p.x, h - 0.38, p.y), Vector3.ONE * rng.randf_range(0.90, 1.55), Vector3(0.0, yaw, 0.0), 480.0, false)
	if include_shore_rocks:
		# Scatter picturesque weathered coastal rocks & biome-appropriate shoreline trees flanking the marina pier!
		for j in 8:
			var s_ang := rng.randf() * TAU
			var sp := center_xz + Vector2(cos(s_ang), sin(s_ang)) * rng.randf_range(outer_r * 0.75, outer_r * 1.65)
			if world.road_distance(sp) < 10.5:
				continue
			var s_blocked := false
			for ap in avoid_pts:
				if sp.distance_to(ap as Vector2) < 4.5:
					s_blocked = true
					break
			if s_blocked:
				continue
			var sh: float = world.height(sp)
			if sh >= world.SEA - 0.55 and sh <= world.SEA + 2.4:
				art.stamp_glb("rock_moss" if (j % 2 == 0 and world.map_id == 0) else "boulder", Vector3(sp.x, sh - 0.38, sp.y), Vector3.ONE * rng.randf_range(1.6, 2.9), Vector3(0.0, rng.randf() * TAU, 0.0), 750.0, false)
			elif sh > world.SEA + 2.4 and sh < world.SEA + 9.0 and j < 4:
				var shore_tree := "snow_pine" if world.map_id == 2 else "palm"
				art.stamp_glb(shore_tree, Vector3(sp.x, sh - 0.35, sp.y), Vector3.ONE * rng.randf_range(9.5, 13.5), Vector3(0.0, rng.randf() * TAU, 0.0), 1600.0, false)


func _spawn_boat(scene: PackedScene, pos_xz: Vector2, yaw: float, scale_v := 1.0, is_yacht := true):
	var inst := scene.instantiate() as Node3D
	inst.position = Vector3(pos_xz.x, world.SEA + (0.04 if is_yacht else 0.02), pos_xz.y)
	inst.rotation = Vector3(0.0, yaw, 0.0)
	inst.scale = Vector3.ONE * scale_v
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.visibility_range_end = 480.0 if is_yacht else 340.0
		if m.mesh:
			for s in m.mesh.get_surface_count():
				var bm := m.mesh.surface_get_material(s)
				if bm is StandardMaterial3D:
					var sm := bm.duplicate() as StandardMaterial3D
					sm.vertex_color_use_as_albedo = true
					var sn := sm.resource_name.to_lower()
					if "gelcoat" in sn or "hullnavy" in sn or "glass" in sn or "outboardcowl" in sn:
						sm.clearcoat_enabled = true
						sm.clearcoat = 0.92
						sm.clearcoat_roughness = 0.06
					m.set_surface_override_material(s, sm)
	add_child(inst)
	boats.append({
		"node": inst,
		"base_y": inst.position.y,
		"yaw": yaw,
		"phase": rng.randf() * TAU,
		"amp": 0.14 if is_yacht else 0.10,
	})


func _spawn_story_npc(title: String, role_tag: String, accent: String, p_xz: Vector2, yaw: float, model_idx: int, suit_tint: Color, lines: Array, height_override := INF):
	var h: float = height_override if height_override < 9999.0 else world.height(p_xz)
	var pos := Vector3(p_xz.x, h, p_xz.y)
	var root_n := Node3D.new()
	root_n.position = pos
	root_n.rotation.y = yaw
	var inst := NPC_SCENES[model_idx % NPC_SCENES.size()].instantiate() as Node3D
	root_n.add_child(inst)
	var anime_sh: Shader = preload("res://shaders/anime_char.gdshader")
	for mi_n in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := mi_n as MeshInstance3D
		if not mi or not mi.mesh:
			continue
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 85.0
		for s in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(s)
			if mat is StandardMaterial3D:
				var src_m := mat as StandardMaterial3D
				var mlow := src_m.resource_name.to_lower()
				var sm := ShaderMaterial.new()
				sm.resource_name = src_m.resource_name
				sm.shader = anime_sh
				sm.set_shader_parameter("has_tex", src_m.albedo_texture != null)
				if src_m.albedo_texture: sm.set_shader_parameter("albedo_tex", src_m.albedo_texture)
				var use_a := src_m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or "lash" in mlow or "brow" in mlow or "eyeline" in mlow or "highlight" in mlow or "extra" in mlow or "hair" in mlow
				sm.set_shader_parameter("use_alpha", use_a)
				var tint := src_m.albedo_color
				var mtype := 0
				if "eye" in mlow or "highlight" in mlow: mtype = 3
				elif "hair" in mlow: mtype = 2
				elif "skin" in mlow or "face" in mlow or "body" in mlow: mtype = 1
				elif "cloth" in mlow or "tops" in mlow or "bottoms" in mlow:
					if model_idx == 2:
						tint = tint * Color(0.55, 0.72, 0.96) # Distinct Marina Yacht Captain Navy
					elif model_idx == 3:
						tint = tint * Color(1.08, 0.72, 0.56) # Distinct DJ Sunset Amber
				sm.set_shader_parameter("albedo_tint", tint)
				sm.set_shader_parameter("mat_type", mtype)
				sm.set_shader_parameter("rough_val", 0.14 if mtype == 3 else (0.44 if mtype == 2 else 0.62))
				sm.set_shader_parameter("rim_strength", 0.36 if mtype == 2 else 0.24)
				mi.set_surface_override_material(s, sm)
	add_child(root_n)
	story_npcs.append({
		"node": root_n,
		"pos": pos,
		"base_y": pos.y,
		"yaw": yaw,
		"phase": rng.randf() * TAU,
		"title": title,
		"role": role_tag,
		"accent": accent,
		"lines": lines,
		"cursor": 0,
	})


func _place_terminal(id: int, title: String, chapter_unlock: int, p_xz: Vector2, yaw: float, dialogue: Array):
	# Elevate steel field deck cleanly above sloped local grade (foundation skirt extends 1.06m underground!)
	var h: float = maxf(world.height(p_xz) + 0.36, maxf(world.height(p_xz + Vector2(1.4, 0.0)), world.height(p_xz + Vector2(0.0, 0.9))) + 0.08)
	var pos := Vector3(p_xz.x, h, p_xz.y)
	art.stamp_glb("story_terminal", pos, Vector3.ONE, Vector3(0.0, yaw, 0.0), 650.0, true)
	_add_collider(p_xz, Vector2(1.55, 1.02), yaw, h - 0.2, 2.9, title)
	# Subtle hovering holo-beacon ring above the terminal dish so players spot story objectives cleanly!
	var holo: MeshInstance3D = art.piece(self, "ring", pos + Vector3.UP * 3.45, Vector3(0.75, 0.20, 0.75), "5ef4eb", 2.4)
	holo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add_warm_light(pos + Vector3.UP * 1.65, Color("6cf6ee"), 1.25, 11.0)
	terminals.append({
		"id": id,
		"title": title,
		"chapter_unlock": chapter_unlock,
		"pos": pos,
		"holo": holo,
		"used": false,
		"dialogue": dialogue,
	})


func _build_lived_in_vignettes():
	# ------------------------------------------------------------------
	# 1. 风铃湾海边咖啡露台 (Windbell Espresso & Surf Bar — ~28m NW of START!)
	# ------------------------------------------------------------------
	var cafe_xz: Vector2 = Vector2(-18.0, 564.0)
	var cafe_h: float = world.height(cafe_xz)
	var cafe_pos := Vector3(cafe_xz.x, cafe_h, cafe_xz.y)
	var cafe_yaw := -2.85  # Faces the Windbell Overlook & incoming player walkway with open glass bar, timber roof & awning (ZERO blank back wall!)
	art.stamp_glb("coastal_cafe", cafe_pos - Vector3.UP * 0.14, Vector3.ONE, Vector3(0.0, cafe_yaw, 0.0), 950.0, true)
	_add_collider(cafe_xz, Vector2(3.85, 2.85), cafe_yaw, cafe_h - 0.2, 4.4, "风铃湾海边咖啡亭")
	# Warm cedar resort pergola + glowing Edison café string lights welcoming players down from Windbell Overlook!
	var perg: Node3D = art.node(self, cafe_pos)
	perg.rotation.y = cafe_yaw
	for sx: float in [-3.4, 3.4]:
		art.piece(perg, "trunk", Vector3(sx, 1.7, 3.4), Vector3(0.18, 3.4, 0.18), "6e472b")
		art.piece(perg, "trunk", Vector3(sx, 1.7, 5.8), Vector3(0.18, 3.4, 0.18), "6e472b")
		art.piece(perg, "box", Vector3(sx, 3.42, 4.6), Vector3(0.16, 0.16, 2.8), "7c5030")
	for bi in 5:
		var bz := 3.5 + float(bi) * 0.56
		art.piece(perg, "box", Vector3(0.0, 3.52, bz), Vector3(7.4, 0.10, 0.14), "8a5a36")
	for li in 7:
		var lx := lerpf(-3.1, 3.1, float(li) / 6.0)
		var ly := 3.24 - sin(float(li) / 6.0 * PI) * 0.22
		var bulb: MeshInstance3D = art.piece(perg, "orb", Vector3(lx, ly, 5.75), Vector3(0.11, 0.11, 0.11), "ffd884", 3.6)
		bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	art.fuse(perg)
	_add_warm_light(cafe_pos + Vector3(0.0, 2.8, 0.0), Color("ffcf7a"), 1.8, 16.0)
	cafes.append({"name": "风铃湾海边咖啡亭", "pos": cafe_pos + Vector3(0.0, 0.0, 1.5)})

	# Two beachfront striped umbrella bistro patio tables beside the café (elevated cleanly on buried stone retaining skirts!)
	var cafe_avoid: Array = [cafe_xz, cafe_xz + Vector2(-5.4, 2.6), cafe_xz + Vector2(4.8, 2.8)]
	for p_off: Vector2 in [Vector2(6.4, -1.8), Vector2(-6.2, -3.2)]:
		var tp: Vector2 = cafe_xz + p_off
		cafe_avoid.append(tp)
		if world.road_distance(tp) >= 10.0 and world.height(tp) > world.SEA + 2.0:
			var tp_h := maxf(world.height(tp) + 0.34, maxf(world.height(tp + Vector2(1.3, 0.0)), world.height(tp + Vector2(0.0, 1.3))) + 0.05)
			var tp_yaw := rng.randf() * TAU
			art.stamp_glb("cafe_patio", Vector3(tp.x, tp_h, tp.y), Vector3.ONE, Vector3(0.0, tp_yaw, 0.0), 520.0, true)
			_add_collider(tp, Vector2(1.48, 1.48), tp_yaw, tp_h - 0.2, 2.4, "露天咖啡桌")
	# Illuminated vending kiosk right beside café walkway + lush coastal resort landscaping!
	var vk1: Vector2 = cafe_xz + Vector2(4.8, 2.8)
	if world.road_distance(vk1) >= 9.5:
		var vk1_h := maxf(world.height(vk1) + 0.28, world.height(vk1 + Vector2(0.7, 0.5)) + 0.05)
		art.stamp_glb("vending_kiosk", Vector3(vk1.x, vk1_h, vk1.y), Vector3.ONE, Vector3(0.0, cafe_yaw + 0.5, 0.0), 420.0, false)
		_register_vending(vk1, vk1_h, cafe_yaw + 0.5, "风铃湾能量贩卖机")
	_landscape_hub(cafe_xz, 6.2, 14.5, 16, false, cafe_avoid)

	# Friendly Café Barista NPC: 咖啡师 · 苏禾 (bespoke coastal linen & teal apron barista right on the café terrace!)
	_spawn_story_npc(
		"咖啡师 · 苏禾", "风铃咖啡亭", "ffcf7a",
		cafe_xz + Vector2(2.2, -2.0), cafe_yaw, 0, Color.WHITE,
		[
			"欢迎来到风铃湾咖啡亭！刚手冲好的海盐拿铁，上路前先喝一口提神吧。",
			"昨晚停电后，海面上的轨道环突然发出一阵低鸣，连咖啡机里的豆子都在跟着震动。",
			"露台边上那台加密终端是林溪早上留下的，她说只有行者权限能接通塔台频道。"
		],
		cafe_h + 0.12
	)
	story_npcs[story_npcs.size() - 1]["barista_buff"] = true

	# Story Black-Box Terminal #1 right beside Windbell Café overlook!
	var t1_xz: Vector2 = cafe_xz + Vector2(-5.4, 2.6)
	_place_terminal(
		0, "风铃湾黑匣子终端", 1, t1_xz, cafe_yaw + 0.4,
		[
			{"speaker": "领航员 · 沈岚", "role": "镜海塔台", "accent": "6ef4e8", "text": "信号接通了！干得漂亮，行者。黑匣子记录了昨晚 02:14 来自轨道环的强制静默指令。"},
			{"speaker": "研究员 · 林溪", "role": "风铃湾观测点", "accent": "a6f082", "text": "六座风塔的声学谐振被分批切断了……第一段异常回波正指向西岸的丹枫渡旧港。"},
			{"speaker": "机械师 · 阿哲", "role": "环海补给站", "accent": "ffbe62", "text": "你的「赤隼 GT」已经加满涡轮液停在坡顶啦！开上环海公路按 X 还能切电台，我在前面 24H 补给站等你！"},
		]
	)

	# ------------------------------------------------------------------
	# 2. 环海公路 24H 补给站与赤隼车库 (Skywake Pit-Stop ~260m along coastal loop!)
	# ------------------------------------------------------------------
	var pit := _snap_road_side(280.0, 1.0, 14.5, 16)
	if pit.ok:
		# Lift concrete apron slightly above local coastal grade (foundation skirt extends 1.35m underground!)
		var pit_elev: float = maxf(pit.pos.y + 0.42, maxf(world.height(pit.p + pit.fwd * 4.5), world.height(pit.p - pit.fwd * 4.5)) + 0.12)
		var pit_pad := Vector3(pit.pos.x, pit_elev, pit.pos.z)
		art.stamp_glb("roadside_diner", pit_pad - Vector3.UP * 0.20, Vector3.ONE, Vector3(0.0, pit.yaw, 0.0), 1100.0, true)
		_add_collider(pit.p, Vector2(5.85, 3.85), pit.yaw, pit_pad.y - 0.25, 4.8, "环海 24H 补给站")
		_add_warm_light(pit_pad + Vector3.UP * 3.8, Color("66f4ee"), 2.0, 22.0)
		var vk2: Vector2 = pit.p + pit.fwd * 6.8
		if world.road_distance(vk2) >= 10.0:
			var vk2_h: float = float(world.height(vk2)) + 0.24
			art.stamp_glb("vending_kiosk", Vector3(vk2.x, vk2_h, vk2.y), Vector3.ONE, Vector3(0.0, pit.yaw, 0.0), 460.0, false)
			_register_vending(vk2, vk2_h, pit.yaw, "环海补给贩卖机")
		_landscape_hub(pit.p, 8.2, 15.5, 14, false, [pit.p, vk2])
		cafes.append({"name": "环海 24H 补给站", "pos": pit_pad, "front": -pit.right})
		_spawn_story_npc(
			"机械师 · 阿哲", "赤隼车库", "ffbe62",
			pit.p - pit.fwd * 3.2 - pit.right * 1.4, pit.yaw, 1, Color.WHITE,
			[
				"哟，赤隼开起来顺手吧？双涡轮和海面滑翔翼我都给你调到巅峰状态了！",
				"沿着这条 9 公里环海公路一路向北就能直穿镜海跨海大桥，开车时按 X 可以调频听镜海夜航电台。",
				"最近路上的通勤车都在议论轨道环的蓝光，要是飙到 120 码记得别吓着人家！"
			],
			pit_pad.y + 0.03
		)

	# ------------------------------------------------------------------
	# 3. 风铃湾 & 镜海都会海滨栈桥、白鲸游艇港与渔船 (Harbor Piers & Bobbing Yachts!)
	# ------------------------------------------------------------------
	# A. Windbell Bay South Cove Pier + Luxury Yacht + Fishing Skiffs (verified deep turquoise cove!)
	var wb_shore := _find_shoreline(Vector2(-20.0, 460.0), Vector2(0.0, -1.0), 160)
	if wb_shore.ok:
		var pier_p := Vector3(wb_shore.p.x, world.SEA + 1.32, wb_shore.p.y)
		art.stamp_glb("harbor_pier", pier_p, Vector3.ONE, Vector3(0.0, wb_shore.yaw, 0.0), 1150.0, false)
		_add_warm_light(pier_p + Vector3(wb_shore.dir.x * 12.0, 1.8, wb_shore.dir.y * 12.0), Color("ffd27d"), 1.6, 18.0)
		var side_v := Vector2(-wb_shore.dir.y, wb_shore.dir.x)
		_spawn_boat(YACHT_SCENE, wb_shore.p + wb_shore.dir * 13.5 + side_v * 5.8, wb_shore.yaw + 0.12, 1.0, true)
		_spawn_boat(SKIFF_SCENE, wb_shore.p + wb_shore.dir * 8.0 - side_v * 4.5, wb_shore.yaw - 0.15, 1.0, false)
		_landscape_hub(wb_shore.p - wb_shore.dir * 4.0, 4.5, 16.0, 12, true)

	# B. Mirror Harbor Approach Boardwalk & Luxury Yacht Marina (镜海游艇港!)
	var mh_shore := _find_shoreline(Vector2(500.0, -160.0), Vector2(-0.85, 0.50), 210)
	if mh_shore.ok:
		var mh_pier := Vector3(mh_shore.p.x, world.SEA + 1.32, mh_shore.p.y)
		art.stamp_glb("harbor_pier", mh_pier, Vector3.ONE, Vector3(0.0, mh_shore.yaw, 0.0), 1250.0, false)
		_add_warm_light(mh_pier + Vector3(mh_shore.dir.x * 14.0, 2.0, mh_shore.dir.y * 14.0), Color("70f4ee"), 1.8, 22.0)
		var side_m := Vector2(-mh_shore.dir.y, mh_shore.dir.x)
		_spawn_boat(YACHT_SCENE, mh_shore.p + mh_shore.dir * 14.0 + side_m * 6.0, mh_shore.yaw, 1.08, true)
		_spawn_boat(YACHT_SCENE, mh_shore.p + mh_shore.dir * 18.0 - side_m * 9.5, mh_shore.yaw + 0.25, 0.94, true)
		_spawn_boat(SKIFF_SCENE, mh_shore.p + mh_shore.dir * 7.5 - side_m * 4.6, mh_shore.yaw + 0.1, 1.0, false)

		# Waterfront café terrace right at Mirror Harbor Marina!
		var mh_cafe_xz: Vector2 = mh_shore.p - mh_shore.dir * 12.0 + side_m * 6.0
		if world.height(mh_cafe_xz) > world.SEA + 1.0 and world.road_distance(mh_cafe_xz) >= 10.0:
			var mch: float = world.height(mh_cafe_xz)
			art.stamp_glb("coastal_cafe", Vector3(mh_cafe_xz.x, mch - 0.14, mh_cafe_xz.y), Vector3.ONE, Vector3(0.0, mh_shore.yaw, 0.0), 950.0, false)
			_add_collider(mh_cafe_xz, Vector2(3.85, 2.85), mh_shore.yaw, mch - 0.2, 4.4, "镜海游艇码头咖啡吧")
			var mh_avoid: Array = [mh_cafe_xz, mh_cafe_xz + Vector2(5.5, 2.0), mh_cafe_xz + Vector2(-5.5, 2.0), mh_cafe_xz + side_m * 6.5]
			_landscape_hub(mh_cafe_xz, 6.8, 18.5, 16, true, mh_avoid)
			cafes.append({"name": "镜海游艇码头咖啡吧", "pos": Vector3(mh_cafe_xz.x, mch, mh_cafe_xz.y)})
			for off_m: Vector2 in [Vector2(5.5, 2.0), Vector2(-5.5, 2.0)]:
				var pp: Vector2 = mh_cafe_xz + off_m
				if world.height(pp) > world.SEA + 1.0:
					var pp_h: float = float(world.height(pp)) + 0.28
					var pp_yaw := rng.randf() * TAU
					art.stamp_glb("cafe_patio", Vector3(pp.x, pp_h, pp.y), Vector3.ONE, Vector3(0.0, pp_yaw, 0.0), 480.0, false)
					_add_collider(pp, Vector2(1.48, 1.48), pp_yaw, pp_h - 0.2, 2.4, "码头露台座")
			_spawn_story_npc(
				"游艇船长 · 陈澜", "镜海游艇港", "7ee8ff",
				mh_cafe_xz - mh_shore.dir * 2.5 - side_m * 3.8, mh_shore.yaw, 2, Color.WHITE,
				[
					"镜海港的潮汐比往年静得反常——我的「白鲸号」声纳昨晚测到海底有一股极深的低频脉动。",
					"海面上那些发光的荧光鳐鱼和鲸灵都往圣殿方向聚集，它们比人类更早听见了风塔的呼唤。",
					"沿着镜海大道往北就是垂星高地，等你点亮所有风塔，我免费带你出海兜风！"
				]
			)
			# Story Black-Box Terminal #3 at Mirror Harbor Marina!
			_place_terminal(
				2, "镜海港声纳终端", 3, mh_cafe_xz + side_m * 6.5, mh_shore.yaw - 0.3,
				[
					{"speaker": "领航员 · 沈岚", "role": "镜海塔台", "accent": "6ef4e8", "text": "镜海港声纳和轨道环数据对上了！匿名频道 ZERO 没撒谎——深海海沟正在积蓄地壳共振。"},
					{"speaker": "匿名频道 · ZERO", "role": "轨道环核心", "accent": "ff8a6b", "text": "「苍穹协议」并非封锁，而是平衡。重启全部六座风塔，才能将海沟的过载潮汐安全泄向平流层。"},
					{"speaker": "游艇船长 · 陈澜", "role": "镜海游艇港", "accent": "7ee8ff", "text": "怪不得昨晚海面浮起那么多水母光带……行者，去唤醒雪山与圣殿的风塔吧，全岛都在等你！"},
				]
			)

	# ------------------------------------------------------------------
	# 4. 西湾旧港木栈桥与丹枫渡黑匣子前哨 (West Cove Pier + Maple Terminal #2!)
	# ------------------------------------------------------------------
	var mp_shore := _find_shoreline(Vector2(-30.0, 440.0), Vector2(-0.50, -0.86), 160)
	if mp_shore.ok:
		var mp_pier := Vector3(mp_shore.p.x, world.SEA + 1.32, mp_shore.p.y)
		art.stamp_glb("harbor_pier", mp_pier, Vector3.ONE, Vector3(0.0, mp_shore.yaw, 0.0), 1050.0, false)
		var side_mp := Vector2(-mp_shore.dir.y, mp_shore.dir.x)
		_spawn_boat(SKIFF_SCENE, mp_shore.p + mp_shore.dir * 10.5 + side_mp * 4.5, mp_shore.yaw + 0.3, 1.0, false)
		_spawn_boat(SKIFF_SCENE, mp_shore.p + mp_shore.dir * 14.5 - side_mp * 5.2, mp_shore.yaw - 0.4, 0.92, false)

	var t2_xz := Vector2(-824.0, 324.0)
	_landscape_hub(t2_xz, 3.6, 10.5, 10, false)
	_place_terminal(
		1, "丹枫渡加密暗盒", 2, t2_xz, 0.85,
		[
			{"speaker": "匿名频道 · ZERO", "role": "未知加密源", "accent": "ff8a6b", "text": "……终于有人绕过守卫抵达丹枫渡了。听好，风屿的轨道环并不是为了攻击你们而启动。"},
			{"speaker": "领航员 · 沈岚", "role": "镜海塔台", "accent": "6ef4e8", "text": "等等，是谁切进了我的加密频道？！信号源就在头顶三千米高空的巨型轨道环里！"},
			{"speaker": "匿名频道 · ZERO", "role": "轨道环残响", "accent": "ff8a6b", "text": "去镜海游艇港核对海底声纳日志吧，行者。真相藏在潮汐之下。"},
		]
	)
	_spawn_story_npc(
		"电台主播 · 陆明", "FM 104.2 采风", "ff9676",
		t2_xz + Vector2(4.2, 2.8), -1.1, 3, Color.WHITE,
		[
			"我正在给「FM 104.2 镜海夜航」录秋风穿过枫林的采样，结果录进了一段神秘的轨道摩斯电码！",
			"开车时按 X 切到 104.2，能听见我混音的环海合成器夜航精选。",
			"听说你正在解开六座风塔的秘密？等风平浪静那天，我请你来直播间做一期专访！"
		]
	)

	# ------------------------------------------------------------------
	# 5. 霜冠雪岭高地黑匣子前哨 (Terminal #4 overlooking Frost Crown & Starfall!)
	# ------------------------------------------------------------------
	var t4_xz := Vector2(-978.0, -782.0)
	_landscape_hub(t4_xz, 3.6, 10.5, 10, false)
	_place_terminal(
		3, "霜冠气象站黑匣子", 4, t4_xz, 2.35,
		[
			{"speaker": "研究员 · 林溪", "role": "风铃湾观测点", "accent": "a6f082", "text": "霜冠岭的气象数据同步完成了！高空气流正在向垂星圣殿汇聚，全岛的天气都在呼应你的脚步。"},
			{"speaker": "机械师 · 阿哲", "role": "赤隼车库", "accent": "ffbe62", "text": "最后一段路坡度很陡，可以开飞翼直冲，也可以用滑翔翼乘瀑布上升气流翻过去——祝你一路顺风！"},
		]
	)


	# ------------------------------------------------------------------
	# 6. 镜海都会商业中心广场 (Mirror City Central Commercial Hub — Cafés, Diner, Kiosks, NPCs & Neon Street Circuit!)
	# ------------------------------------------------------------------
	var c_heart: Vector2 = world.CITY
	var c_h: float = world.height(c_heart)
	if c_h > world.SEA + 1.0:
		# Solid collider for Mirror Plaza Fountain in NW Courtyard (CITY + (-30, -30) — 100% clear of SITES[2] Wind Beacon!)
		var fnt_xz := c_heart + Vector2(-30.0, -30.0)
		var fnt_h: float = float(world.height(fnt_xz))
		_add_collider(fnt_xz, Vector2(4.2, 4.2), 0.0, fnt_h - 0.2, 2.6, "镜海喷泉")
		_add_warm_light(Vector3(fnt_xz.x, fnt_h + 4.2, fnt_xz.y), Color("62f6ff"), 2.1, 26.0)
		# SW Courtyard Center (dead center inside 4 palm trees at ±11m!): Mirror City Espresso Flagship Store!
		var mc_cafe := c_heart + Vector2(-30.0, 30.0)
		var mc_ch: float = float(world.height(mc_cafe))
		art.stamp_glb("coastal_cafe", Vector3(mc_cafe.x, mc_ch - 0.10, mc_cafe.y), Vector3.ONE, Vector3(0.0, -2.35, 0.0), 950.0, false)
		_add_collider(mc_cafe, Vector2(3.85, 2.85), -2.35, mc_ch - 0.2, 4.4, "镜海霓虹咖啡馆")
		_add_warm_light(Vector3(mc_cafe.x, mc_ch + 3.2, mc_cafe.y), Color("ffd07a"), 1.9, 18.0)
		cafes.append({"name": "镜海霓虹咖啡馆", "pos": Vector3(mc_cafe.x, mc_ch, mc_cafe.y)})
		for mp_off: Vector2 in [Vector2(6.4, -4.8), Vector2(-4.8, -6.4)]:
			var mpp := mc_cafe + mp_off
			var mpph: float = float(world.height(mpp)) + 0.16
			art.stamp_glb("cafe_patio", Vector3(mpp.x, mpph, mpp.y), Vector3.ONE, Vector3(0.0, 0.6, 0.0), 520.0, false)
			_add_collider(mpp, Vector2(1.48, 1.48), 0.6, mpph - 0.2, 2.4, "镜海露天座")
		var mvk1 := mc_cafe + Vector2(6.5, 4.8)
		var mvk1_h: float = float(world.height(mvk1)) + 0.12
		art.stamp_glb("vending_kiosk", Vector3(mvk1.x, mvk1_h, mvk1.y), Vector3.ONE, Vector3(0.0, -2.35, 0.0), 480.0, false)
		_register_vending(mvk1, mvk1_h, -2.35, "镜海广场能量贩卖机")
		# SE Courtyard Center (dead center inside 4 palm trees!): Mirror City 24H Cyber Ramen & Diner!
		var mc_diner := c_heart + Vector2(30.0, 30.0)
		var mc_dh: float = float(world.height(mc_diner))
		art.stamp_glb("roadside_diner", Vector3(mc_diner.x, mc_dh - 0.12, mc_diner.y), Vector3.ONE, Vector3(0.0, 2.35, 0.0), 1050.0, false)
		_add_collider(mc_diner, Vector2(5.85, 3.85), 2.35, mc_dh - 0.2, 4.8, "镜海 24H 霓虹餐吧")
		_add_warm_light(Vector3(mc_diner.x, mc_dh + 3.8, mc_diner.y), Color("5ef6ee"), 2.1, 22.0)
		cafes.append({"name": "镜海 24H 霓虹餐吧", "pos": Vector3(mc_diner.x, mc_dh, mc_diner.y)})
		var mvk2 := mc_diner + Vector2(-7.8, -5.2)
		var mvk2_h: float = float(world.height(mvk2)) + 0.12
		art.stamp_glb("vending_kiosk", Vector3(mvk2.x, mvk2_h, mvk2.y), Vector3.ONE, Vector3(0.0, 2.35, 0.0), 480.0, false)
		_register_vending(mvk2, mvk2_h, 2.35, "镜海餐吧特调贩卖机")
		# NE Courtyard: Transit Bus Shelters + Twin Iconic Neon Billboards framing Mirror Plaza!
		var bs_p := c_heart + Vector2(30.0, -30.0)
		var bs_h: float = float(world.height(bs_p))
		art.stamp_glb("bus_shelter", Vector3(bs_p.x, bs_h - 0.04, bs_p.y), Vector3.ONE, Vector3(0.0, 0.75, 0.0), 680.0, false)
		_add_collider(bs_p, Vector2(2.82, 1.22), 0.75, bs_h - 0.2, 3.2, "镜海公交站")
		for side_x: float in [-1.0, 1.0]:
			var bb_p := c_heart + Vector2(side_x * 42.0, -40.0)
			var bb_h: float = float(world.height(bb_p))
			var bb_yaw := -0.75 if side_x < 0.0 else 0.75
			art.stamp_glb("neon_billboard", Vector3(bb_p.x, bb_h - 0.18, bb_p.y), Vector3.ONE, Vector3(0.0, bb_yaw, 0.0), 1400.0, false)
			_add_collider(bb_p, Vector2(4.75, 1.12), bb_yaw, bb_h - 0.2, 9.5, "镜海霓虹广告牌")
		# Interactive Mirror City Street-Race Host NPC (pressing E launches the Mirror City Neon Boulevard Circuit!)
		_spawn_story_npc(
			"街头车神 · 夜影", "镜海霓虹巡回赛", "ffbe58",
			c_heart + Vector2(-13.5, 13.5), -2.35, 3, Color.WHITE,
			[
				"哟，终于来镜海都会了！敢不敢挑战「镜海霓虹巡回赛」？七道发光霓虹门绕城一圈，开车滑翔都行！",
				"广场周边藏着 6 座天际弹射跳台，踩上去能直接飞上摩天大楼楼顶——楼顶还有 6 个金色宝箱等你拿！"
			]
		)
		story_npcs[story_npcs.size() - 1]["city_race"] = true
		# Interactive Mirror City Plaza Barista Hostess NPC (also serves complimentary「都市特调」60s speed buff!)
		_spawn_story_npc(
			"咖啡主理人 · 露西", "镜海商业广场", "6ef8f0",
			mc_cafe + Vector2(4.4, -4.6), -2.35, 0, Color.WHITE,
			[
				"欢迎光临镜海广场！这杯「都市特调海盐拿铁」送你提神，60 秒内跑酷与滑翔都附带疾风加速！",
				"街头驶过的每一辆通勤跑车都能按 E 瞬间征用并同步专属车漆，去逛逛整座镜海都会吧！"
			]
		)
		story_npcs[story_npcs.size() - 1]["barista_buff"] = true


func _build_highway_landmarks():
	var total: float = world.track.get_baked_length()
	# 8 Iconic GTA Pacific Highway Neon Art Billboards positioned at dramatic coastal curves!
	for i in 8:
		var d := fposmod(160.0 + float(i) * (total / 8.0), total)
		var side := 1.0 if i % 2 == 0 else -1.0
		var spot := _snap_road_side(d, side, 15.8, 12)
		if spot.ok:
			# Angle billboard 32 degrees toward oncoming drivers so it reads dramatically down the highway!
			var face_dir: Vector2 = (-spot.fwd * 0.82 - spot.right * side * 0.56).normalized()
			var byaw := atan2(-face_dir.x, -face_dir.y)
			art.stamp_glb("neon_billboard", spot.pos - Vector3.UP * 0.25, Vector3.ONE, Vector3(0.0, byaw, 0.0), 1400.0, false)
			_add_collider(spot.p, Vector2(4.75, 1.12), byaw, spot.pos.y - 0.25, 9.5, "环海广告牌")

	# 7 Curved Glass Coastal Bus Shelters + Illuminated Vending Kiosks along scenic highway pullouts!
	for i in 7:
		var d := fposmod(95.0 + float(i) * (total / 7.0), total)
		var side := -1.0 if i % 2 == 0 else 1.0
		var spot := _snap_road_side(d, side, 11.4, 10)
		if spot.ok:
			art.stamp_glb("bus_shelter", spot.pos - Vector3.UP * 0.08, Vector3.ONE, Vector3(0.0, spot.yaw, 0.0), 680.0, false)
			_add_collider(spot.p, Vector2(2.82, 1.22), spot.yaw, spot.pos.y - 0.15, 3.2, "海岸候车亭")
			var vk_p: Vector2 = spot.p + spot.fwd * 3.4
			if world.road_distance(vk_p) >= 9.6 and world.height(vk_p) > world.SEA + 2.0:
				var vkh: float = float(world.height(vk_p)) - 0.04
				art.stamp_glb("vending_kiosk", Vector3(vk_p.x, vkh, vk_p.y), Vector3.ONE, Vector3(0.0, spot.yaw, 0.0), 420.0, false)
				_register_vending(vk_p, vkh, spot.yaw, "海岸自动售货机")


func _build_speed_traps():
	# 6 Forza Horizon-style Coastal Highway Speed-Trap Gates ("环海测速门") cleanly flanking the road (ZERO road obstacles!)
	var total: float = world.track.get_baked_length()
	var names := ["风铃湾海滨直道", "丹枫弯道冲刺", "西湾跨海长桥", "镜海大道极速区", "赤霞海岸发卡弯", "霜冠雪岭冲坡"]
	var offsets := [130.0, 1540.0, 3080.0, 4640.0, 6190.0, 7740.0]
	for i in offsets.size():
		var d := fposmod(offsets[i], total)
		var fr := _road_frame(d)
		var center_xz: Vector2 = fr.p
		var h: float = world.height(center_xz)
		if h < world.SEA + 1.5: continue
		var yaw := atan2(-fr.fwd.x, -fr.fwd.y)
		var gate := Node3D.new()
		gate.position = Vector3(center_xz.x, h, center_xz.y)
		gate.rotation.y = yaw
		# Twin sleek coastal telemetry pylons placed at ±9.8m (well clear of road & chase camera; zero client-only terrain solid divergence!)
		for sx: float in [-1.0, 1.0]:
			art.piece(gate, "box", Vector3(sx * 9.8, 2.9, 0.0), Vector3(0.42, 6.2, 0.52), "1e2d3e")
			art.piece(gate, "box", Vector3(sx * 9.55, 3.2, 0.0), Vector3(0.14, 5.2, 0.22), "5cf4eb", 2.2)
			art.piece(gate, "gem", Vector3(sx * 9.8, 6.35, 0.0), Vector3(0.32, 0.72, 0.32), "ffdc72", 2.6)
		# High overhead holographic speed-sensor laser beam at y=6.1m (zero collision!)
		art.piece(gate, "box", Vector3(0.0, 6.05, 0.0), Vector3(19.4, 0.14, 0.16), "64f8f0", 2.4)
		art.piece(gate, "box", Vector3(0.0, 6.32, 0.0), Vector3(3.8, 0.36, 0.24), "152434")
		art.piece(gate, "box", Vector3(0.0, 6.32, 0.14), Vector3(3.2, 0.14, 0.06), "ffdc72", 2.8)
		art.fuse(gate)
		for mi in gate.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			(mi as MeshInstance3D).visibility_range_end = 720.0
		add_child(gate)
		speed_traps.append({
			"id": i,
			"name": names[i],
			"xz": center_xz,
			"pos": gate.position,
			"cd": 0.0,
		})


func _build_highway_traffic():
	# 16 High-Poly Sculpted GT Sports Coupes cruising both lanes of the full 8.97km Coastal Loop (ZERO origami sinking sedans!)
	var total: float = world.track.get_baked_length()
	var count := 16
	var base_parts: Array = []
	var tmp := SUPERCAR_SCENE.instantiate()
	for mi_n in tmp.find_children("*", "MeshInstance3D", true, false):
		var mi := mi_n as MeshInstance3D
		if not mi or not mi.mesh: continue
		var mdup: Mesh = mi.mesh.duplicate() as Mesh
		for s in mdup.get_surface_count():
			var sm := mdup.surface_get_material(s)
			if sm is StandardMaterial3D:
				var dm := (sm as StandardMaterial3D).duplicate() as StandardMaterial3D
				var sn := dm.resource_name.to_lower()
				if "glass" in sn and "taillight" not in sn:
					dm.albedo_color = Color(0.05, 0.10, 0.16)
					dm.roughness = 0.08
					dm.metallic = 0.32
				elif "taillight" in sn:
					dm.emission_enabled = true
					dm.emission = Color(1.0, 0.14, 0.06)
					dm.emission_energy_multiplier = 2.4
				elif "projector" in sn or "led" in sn:
					dm.emission_enabled = true
					dm.emission = Color(0.95, 0.97, 1.0)
					dm.emission_energy_multiplier = 2.4
				elif "tire" in sn or "rubber" in sn or "chassis" in sn or "under" in sn or "dark" in sn or "black" in sn or dm.albedo_color.get_luminance() < 0.22:
					dm.albedo_color = Color(0.055, 0.06, 0.07)
					dm.roughness = 0.86
					dm.metallic = 0.05
				elif "rim" in sn or "alloy" in sn or "chrome" in sn or "silver" in sn or mi.name.begins_with("Wheel"):
					dm.albedo_color = Color(0.24, 0.27, 0.31)
					dm.metallic = 0.72
					dm.roughness = 0.30
				mdup.surface_set_material(s, dm)
		base_parts.append([mi.name, mdup, mi.position])
	tmp.free()
	var car_labels := ["星海GT", "赤霞超跑", "碧浪轿跑", "琥珀GT", "午夜巡航车", "珊瑚敞篷车", "翡翠超跑", "流银轿跑"]
	for i in count:
		var car_node := Node3D.new()
		var paint_hex: String = CAR_PAINTS[i % CAR_PAINTS.size()]
		var paint_mat: Material = art.paint(paint_hex, 0.0, "lacquer")
		for entry in base_parts:
			var part := MeshInstance3D.new()
			part.mesh = entry[1]
			part.position = entry[2]
			if String(entry[0]) == "BodyPaint":
				part.material_override = paint_mat
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			part.visibility_range_end = 680.0
			car_node.add_child(part)
		# Crisp grounded chassis contact shadow blob so every highway car sits planted on asphalt & bridges!
		var sh: MeshInstance3D = art.blob(car_node, Vector2(3.72, 6.48), true)
		sh.position.y = 0.05
		sh.visibility_range_end = 420.0
		add_child(car_node)
		var dir_sign := 1.0 if i < 8 else -1.0
		var start_d := fposmod(float(i % 8) * (total / 8.0) + (180.0 if dir_sign > 0 else 440.0), total)
		var fr0 := _road_frame(start_d)
		var p0_xz: Vector2 = fr0.p + fr0.right * (3.05 * dir_sign)
		var h0: float = maxf(float(world.height(p0_xz)), float(world.deck_height(p0_xz, 260.0)))
		car_node.position = Vector3(p0_xz.x, h0 + 0.04, p0_xz.y)
		var f0 := Vector3(fr0.fwd.x * dir_sign, 0.0, fr0.fwd.y * dir_sign).normalized()
		car_node.rotation.y = atan2(-f0.x, -f0.z)
		car_node.reset_physics_interpolation()
		highway_cars.append({
			"node": car_node,
			"dist": start_d,
			"dir": dir_sign,
			"lane": 3.05 * dir_sign,
			"base_speed": rng.randf_range(16.0, 23.0),
			"speed": 18.0,
			"paint": paint_hex,
			"label": car_labels[i % car_labels.size()],
			"stopped_t": 0.0,
			"hidden_t": 0.0,
			"bubble": "",
			"bubble_t": 0.0,
			"head_mats": [],
			"tail_mats": [],
		})


# ==============================================================================
# GTA-Style Comms Dialogue, Chapter Banners, Car Radio & Interactive Prompts
# ==============================================================================
func say(speaker: String, role: String, accent: String, text_str: String, dur := 5.0):
	comms_queue.append({
		"speaker": speaker,
		"role": role,
		"accent": Color(accent),
		"text": text_str,
		"dur": dur,
	})


func announce_chapter(idx: int):
	var ci := clampi(idx, 0, CHAPTERS.size() - 1)
	if ci <= chapter and intro_fired:
		return
	chapter = ci
	var ch: Dictionary = CHAPTERS[ci]
	banner_tag = ch.tag
	banner_title = ch.title
	banner_sub = ch.goal
	banner_total = 4.6
	banner_timer = banner_total


func current_objective() -> String:
	if world and world.map_id == world.MapId.DESERT:
		return "探索赤阳哨塔与大峡谷遗迹，点亮六座沙海共鸣塔"
	if world and world.map_id == world.MapId.FROST:
		return "穿越极光雪原与霜镜要塞，点亮六座冰川共鸣塔"
	return String(CHAPTERS[clampi(chapter, 0, CHAPTERS.size() - 1)].goal)


func nearest_terminal(pos: Vector3, max_dist := 5.8) -> int:
	var best := -1
	var best_d := max_dist
	for i in terminals.size():
		var d := pos.distance_to(terminals[i].pos)
		if d < best_d:
			best_d = d
			best = i
	return best


func nearest_story_npc(pos: Vector3, max_dist := 6.2) -> int:
	var best := -1
	var best_d := max_dist
	for i in story_npcs.size():
		var d := pos.distance_to(story_npcs[i].pos)
		if d < best_d:
			best_d = d
			best = i
	return best


func nearest_cafe(pos: Vector3, max_dist := 6.8) -> int:
	var best := -1
	var best_d := max_dist
	for i in cafes.size():
		var d := pos.distance_to(cafes[i].pos)
		if d < best_d:
			best_d = d
			best = i
	return best


func nearest_vending(pos: Vector3, max_dist := 4.4) -> int:
	var best := -1
	var best_d := max_dist
	for i in vending_kiosks.size():
		var d := pos.distance_to(vending_kiosks[i].pos)
		if d < best_d:
			best_d = d
			best = i
	return best


func nearest_traffic_car(pos: Vector3, max_dist := 5.6) -> Dictionary:
	var best := {}
	var best_d := max_dist
	for c in highway_cars:
		if float(c.get("hidden_t", 0.0)) > 0.0: continue
		var cn: Node3D = c.node
		if not is_instance_valid(cn) or not cn.visible: continue
		var d := pos.distance_to(cn.position)
		if d < best_d:
			best_d = d
			best = {"ok": true, "kind": "highway", "ref": c, "node": cn, "paint": String(c.paint), "label": String(c.label), "pos": cn.position, "yaw": cn.rotation.y}
	if world:
		for c in world.traffic:
			if float(c.get("hidden_t", 0.0)) > 0.0: continue
			var cn: Node3D = c.node
			if not is_instance_valid(cn) or not cn.visible: continue
			var d := pos.distance_to(cn.position)
			if d < best_d:
				best_d = d
				best = {"ok": true, "kind": "city", "ref": c, "node": cn, "paint": String(c.paint), "label": String(c.label), "pos": cn.position, "yaw": cn.rotation.y}
	return best


func commandeer_traffic_car(hit: Dictionary, sound_ref = null) -> Dictionary:
	if not hit.get("ok", false): return {}
	var ref: Dictionary = hit.ref
	var cn: Node3D = hit.node
	ref.hidden_t = 28.0
	ref.stopped_t = 0.0
	ref.bubble = ""
	ref.bubble_t = 0.0
	cn.visible = false
	if sound_ref:
		sound_ref.play("buzz", -11.0, 0.88)
	return {"pos": hit.pos, "yaw": float(hit.yaw), "paint": String(hit.paint), "label": String(hit.label)}


func _push_out_obb(xz: Vector2, center: Vector2, half: Vector2, yaw: float, radius: float) -> Dictionary:
	var rel := xz - center
	var ca := cos(yaw)
	var sa := sin(yaw)
	# World-to-local rotation matching Node3D.rotation.y = yaw (Basis.x=(cos,0,-sin), Basis.z=(sin,0,cos))
	var lx := rel.x * ca - rel.y * sa
	var lz := rel.x * sa + rel.y * ca
	var ex := half.x + radius
	var ez := half.y + radius
	if absf(lx) >= ex or absf(lz) >= ez:
		return {"hit": false, "pos": xz}
	var px := ex - absf(lx)
	var pz := ez - absf(lz)
	if px < pz:
		lx = ex if lx >= 0.0 else -ex
	else:
		lz = ez if lz >= 0.0 else -ez
	var wx := center.x + lx * ca + lz * sa
	var wz := center.y - lx * sa + lz * ca
	return {"hit": true, "pos": Vector2(wx, wz)}


func resolve_prop_collision(xz: Vector2, alt: float, radius: float) -> Dictionary:
	var out := xz
	var hit := false
	var roof_y := -INF
	for col in prop_colliders:
		var c_xz: Vector2 = col.xz
		var max_r: float = float(col.bound) + radius + 0.5
		if out.distance_squared_to(c_xz) > max_r * max_r: continue
		var base_y: float = float(col.base_y)
		var top_y: float = float(col.top_y)
		if alt < base_y - 1.5 or alt > top_y + 0.15: continue
		var res := _push_out_obb(out, c_xz, col.half, float(col.yaw), radius)
		if res.hit:
			if alt >= top_y - 0.45:
				roof_y = maxf(roof_y, top_y)
			else:
				out = res.pos
				hit = true
	for npc in story_npcs:
		var np: Vector3 = npc.pos
		if absf(alt - np.y) > 2.2: continue
		var np2 := Vector2(np.x, np.z)
		var min_d := radius + 0.52
		var diff := out - np2
		var d := diff.length()
		if d < min_d:
			out = np2 + (diff / maxf(0.01, d)) * min_d
			hit = true
	return {"pos": out, "hit": hit, "roof_y": roof_y}


func resolve_traffic_collision(xz: Vector2, alt: float, radius: float, is_car: bool) -> Dictionary:
	var out := xz
	var hit := false
	var roof_y := -INF
	var hit_pos := Vector3.ZERO
	var hit_bubble := ""
	var car_half := Vector2(0.96, 2.15)
	var max_r := car_half.length() + radius + 0.6
	var all_lists: Array = [highway_cars]
	if world: all_lists.append(world.traffic)
	if world and world.life: all_lists.append(world.life.neon_crew)
	for lst in all_lists:
		for c in lst:
			if float(c.get("hidden_t", 0.0)) > 0.0: continue
			var cn: Node3D = c.node
			if not is_instance_valid(cn) or not cn.visible: continue
			var c_xz := Vector2(cn.position.x, cn.position.z)
			if out.distance_squared_to(c_xz) > max_r * max_r: continue
			var cy := cn.position.y
			if alt < cy - 1.2 or alt > cy + 1.65: continue
			var res := _push_out_obb(out, c_xz, car_half, cn.rotation.y, radius)
			if res.hit:
				if not is_car and alt >= cy + 1.05:
					roof_y = maxf(roof_y, cy + 1.48)
				else:
					out = res.pos
					hit = true
					hit_pos = cn.position
					if c.has("stopped_t"):
						c.stopped_t = 3.4
						c.speed = 0.0
					if c.has("bubble_t") and float(c.bubble_t) <= 0.2:
						c.bubble = DRIVER_BUMP_LINES[rng.randi() % DRIVER_BUMP_LINES.size()]
						c.bubble_t = 3.4
						hit_bubble = String(c.bubble)
	return {"pos": out, "hit": hit, "roof_y": roof_y, "car_pos": hit_pos, "bubble": hit_bubble}


func interact_hint(pos: Vector3) -> String:
	var ti := nearest_terminal(pos)
	if ti >= 0:
		var t: Dictionary = terminals[ti]
		return "E    重播 %s 加密记录" % t.title if t.used else "E    接入 %s · 推进剧情" % t.title
	var ni := nearest_story_npc(pos)
	if ni >= 0:
		var sn: Dictionary = story_npcs[ni]
		if sn.get("city_race", false):
			return "E    与 %s 开启「镜海霓虹巡回赛」" % String(sn.title)
		if sn.get("barista_buff", false):
			return "E    与 %s 交谈 · 领取都市特调 (60s 疾风加速)" % String(sn.title)
		return "E    与 %s 交谈" % String(sn.title)
	var ci := nearest_cafe(pos)
	if ci >= 0:
		return "E    在 %s 点一杯特调 · 回满状态 + 60s 疾风加速" % String(cafes[ci].name)
	var vi := nearest_vending(pos)
	if vi >= 0:
		return "E    %s · 购买特调能量饮 (回满状态 + 60s 疾风加速)" % String(vending_kiosks[vi].name)
	return ""


func trigger_terminal(idx: int) -> Dictionary:
	if idx < 0 or idx >= terminals.size():
		return {}
	var t: Dictionary = terminals[idx]
	var first_time: bool = not t.used
	t.used = true
	comms_queue.clear()
	active_line = {}
	line_timer = 0.0
	for item in t.dialogue:
		say(item.speaker, item.role, item.accent, item.text, 5.2)
	if first_time:
		announce_chapter(maxi(chapter + 1, int(t.chapter_unlock)))
	return {"pos": t.pos, "title": t.title, "first": first_time}


func talk_story_npc(idx: int) -> Dictionary:
	if idx < 0 or idx >= story_npcs.size():
		return {}
	var npc: Dictionary = story_npcs[idx]
	var lines: Array = npc.lines
	var txt: String = String(lines[int(npc.cursor) % lines.size()])
	npc.cursor = (int(npc.cursor) + 1) % lines.size()
	comms_queue.clear()
	active_line = {}
	line_timer = 0.0
	say(npc.title, npc.role, npc.accent, txt, 5.2)
	return {"pos": npc.pos, "title": npc.title, "text": txt}


func cycle_radio(sound_ref = null) -> Dictionary:
	radio_index = (radio_index + 1) % RADIO_STATIONS.size()
	radio_toast_timer = 3.8
	radio_dj_timer = 4.5
	radio_chord_timer = 0.35
	var st: Dictionary = RADIO_STATIONS[radio_index]
	if sound_ref:
		sound_ref.play("click", -13.0, 1.12 if radio_index < 3 else 0.78)
	return st


func on_tower_lit(lit_count: int, site_name: String):
	if lit_count == 1:
		announce_chapter(maxi(chapter, 1))
		say("领航员 · 沈岚", "镜海塔台", "6ef4e8", "%s 共鸣重启成功！环海公路频段已解锁，下一站追踪指向丹枫渡。" % site_name, 5.4)
	elif lit_count == 2:
		announce_chapter(maxi(chapter, 2))
		say("匿名频道 · ZERO", "轨道环残响", "ff8a6b", "两座风塔恢复了脉冲……海底潮汐压力下降了 14%。继续前进，行者。", 5.4)
	elif lit_count == 4:
		announce_chapter(maxi(chapter, 3))
		say("机械师 · 阿哲", "赤隼车库", "ffbe62", "全岛四座塔光柱冲天啦！我们在咖啡亭屋顶都看得清清楚楚！", 5.2)
	elif lit_count >= 5:
		announce_chapter(4)
		say("领航员 · 沈岚", "镜海塔台", "6ef4e8", "五塔谐振就绪！垂星圣殿的轨道屏障已打开，全频道为你护航——去完成苍穹唤醒！", 6.0)


func tick(dt: float, player_pos: Vector3, player_speed: float, driving: bool, gliding: bool, in_play: bool, sound_ref = null):
	time += dt
	var total: float = world.track.get_baked_length()

	# 1. Animate Gently Bobbing Luxury Yachts & Harbor Fishing Skiffs
	for b in boats:
		var node: Node3D = b.node
		var ph: float = b.phase + time * 1.15
		node.position.y = float(b.base_y) + sin(ph) * float(b.amp)
		node.rotation.x = sin(ph * 0.85) * 0.025
		node.rotation.z = cos(ph * 0.72) * 0.032

	# 2. Spin Terminal Holo Rings & Smooth Dusk Warm Lights
	var night_glow := clampf(world.twilight * 1.35 + 0.18, 0.18, 1.45)
	for t in terminals:
		var h: Node3D = t.holo
		if is_instance_valid(h):
			h.rotation.y += dt * (2.4 if not t.used else 0.9)
			h.position.y = t.pos.y + 3.45 + sin(time * 2.6 + float(t.id)) * 0.14
	for l in world_lights:
		l.light_energy = night_glow * 1.35

	# 2b. Living Idle Breathing & Friendly Player-Greeting Turn for all 4 Story NPCs!
	for npc in story_npcs:
		var nd: Node3D = npc.node
		if not is_instance_valid(nd):
			continue
		var ph_n: float = time * 1.9 + float(npc.phase)
		nd.scale = Vector3(1.0, 1.0 + sin(ph_n) * 0.012, 1.0)
		var target_yaw: float = float(npc.yaw)
		var dp: Vector3 = player_pos - nd.position
		if dp.length_squared() < 64.0:
			target_yaw = atan2(-dp.x, -dp.z)
		nd.rotation.y = lerp_angle(nd.rotation.y, target_yaw, minf(1.0, dt * 3.2))

	# 3. Animate 16 Living Coastal Highway Civilian Cars (2 lanes + polite GTA player yield + solid stop/commandeer!)
	var p_flat := Vector2(player_pos.x, player_pos.z)
	for c in highway_cars:
		var n: Node3D = c.node
		if float(c.bubble_t) > 0.0:
			c.bubble_t = maxf(0.0, float(c.bubble_t) - dt)
			if float(c.bubble_t) <= 0.0: c.bubble = ""
		if float(c.hidden_t) > 0.0:
			c.hidden_t = maxf(0.0, float(c.hidden_t) - dt)
			n.visible = false
			continue
		n.visible = true
		var prev_pos := n.position
		# Fast-path distant highway cars (>560m away): advance distance only without 7 terrain/deck ray queries per frame!
		if prev_pos.distance_squared_to(player_pos) > 560.0 * 560.0 and float(c.stopped_t) <= 0.0:
			c.dist = fposmod(float(c.dist) + float(c.dir) * float(c.base_speed) * dt, total)
			var fr_far := _road_frame(c.dist)
			var fp2: Vector2 = fr_far.p + fr_far.right * float(c.lane)
			n.position = Vector3(fp2.x, player_pos.y, fp2.y)
			continue
		var fr := _road_frame(c.dist)
		var pos2: Vector2 = fr.p + fr.right * float(c.lane)
		var fwd2: Vector2 = fr.fwd * float(c.dir)
		var target_spd: float = float(c.base_speed)
		if float(c.stopped_t) > 0.0:
			c.stopped_t = maxf(0.0, float(c.stopped_t) - dt)
			target_spd = 0.0
		else:
			# Politely yield & brake if player or player's car is right ahead in same lane!
			var to_p := p_flat - pos2
			var ahead := to_p.dot(fwd2)
			var lateral := absf(to_p.dot(fr.right))
			if ahead > -2.0 and ahead < 18.0 and lateral < 4.5 and absf(player_pos.y - n.position.y) < 4.5:
				target_spd = 0.0
		c.speed = move_toward(float(c.speed), target_spd, dt * (24.0 if target_spd < 1.0 else 10.0))
		var h_em := lerpf(0.6, 3.8, clampf(1.0 - world.light_level + world.twilight * 0.65, 0.0, 1.0))
		var t_em := 4.4 if target_spd < 1.0 else lerpf(1.2, 3.4, clampf(1.0 - world.light_level + world.twilight * 0.65, 0.0, 1.0))
		for hm: StandardMaterial3D in c.head_mats: hm.emission_energy_multiplier = h_em
		for tm: StandardMaterial3D in c.tail_mats: tm.emission_energy_multiplier = t_em
		c.dist = fposmod(float(c.dist) + float(c.dir) * float(c.speed) * dt, total)

		var fr2 := _road_frame(c.dist)
		var np2: Vector2 = fr2.p + fr2.right * float(c.lane)
		var f2: Vector2 = fr2.fwd * float(c.dir)
		var d_y: float = float(world.deck_height(np2, 260.0))
		var g_y: float = float(world.height(np2))
		var h_c: float = maxf(g_y, d_y)
		var h_f: float = maxf(float(world.height(np2 + f2 * 2.1)), float(world.deck_height(np2 + f2 * 2.1, 260.0)))
		var h_r: float = maxf(float(world.height(np2 - f2 * 2.1)), float(world.deck_height(np2 - f2 * 2.1, 260.0)))
		var h_y: float = maxf(h_c, (h_f + h_r) * 0.5)
		var n_vec: Vector3 = (world.deck_normal(np2, 260.0) if d_y > g_y - 0.5 else world.slope(np2)).normalized()
		n.position = Vector3(np2.x, h_y + 0.06, np2.y)
		var f_flat := Vector3(f2.x, 0.0, f2.y).normalized()
		var right3 := f_flat.cross(n_vec).normalized()
		var slope_fwd := n_vec.cross(right3).normalized()
		n.basis = Basis(right3, n_vec, -slope_fwd)
		if prev_pos.distance_squared_to(n.position) > 400.0:
			n.reset_physics_interpolation()

	# 4. Story Comms Queue, Chapter Banner & GTA Reactive World Triggers (only in active open-world PLAY!)
	if banner_timer > 0.0:
		banner_timer = maxf(0.0, banner_timer - dt)
	if radio_toast_timer > 0.0:
		radio_toast_timer = maxf(0.0, radio_toast_timer - dt)

	if not in_play:
		return

	play_elapsed += dt
	if not intro_fired and play_elapsed >= 1.6:
		intro_fired = true
		announce_chapter(0)
		say("领航员 · 沈岚", "镜海塔台", "6ef4e8", "行者，听得到吗？昨晚全岛六座风塔突然同时静默——你的「赤隼 GT」就停在前方路边。", 5.2)
		say("领航员 · 沈岚", "镜海塔台", "6ef4e8", "顺着风铃坡往下走几步就是海边咖啡亭，林溪在那留了台加密黑匣子；你也可以直接驱车巡游全岛。", 5.6)

	# Process Comms Subtitle Queue
	if line_timer > 0.0:
		line_timer = maxf(0.0, line_timer - dt)
		if line_timer <= 0.0:
			active_line = {}
	if active_line.is_empty() and not comms_queue.is_empty():
		active_line = comms_queue.pop_front()
		line_duration = float(active_line.dur)
		line_timer = line_duration
		if sound_ref:
			sound_ref.play("click", -20.0, 1.15)

	# Dynamic GTA World Immersion Triggers!
	if driving and not _was_driving:
		if radio_index == 3 and not seen_flags.has("first_drive"):
			radio_index = 0  # Auto-tune FM 98.4 Windbell Coast Lo-Fi on your first GTA cruise!
			radio_toast_timer = 3.6
		if not seen_flags.has("first_drive"):
			seen_flags["first_drive"] = true
			say("机械师 · 阿哲", "赤隼车库", "ffbe62", "赤隼点火！按 X 键可以随时切换岛上三个车载电台，按住 Shift 喷射氮气加速！", 5.0)
	_was_driving = driving

	high_speed_cd = maxf(0.0, high_speed_cd - dt)
	if driving and player_speed > 31.0 and high_speed_cd <= 0.0 and not seen_flags.has("speed_110") and active_line.is_empty():
		seen_flags["speed_110"] = true
		high_speed_cd = 90.0
		say("机械师 · 阿哲", "赤隼车库", "ffbe62", "时速破 110 了！这声浪听着真过瘾——注意前面环海弯道和岛民通勤车！", 4.6)

	if gliding and player_pos.y > 55.0 and not seen_flags.has("first_glide") and active_line.is_empty():
		seen_flags["first_glide"] = true
		say("领航员 · 沈岚", "镜海塔台", "6ef4e8", "高空上升气流很稳！展开滑翔翼掠过海湾和瀑布的感觉，永远不会腻吧？", 4.6)

	# District arrival flavor comms (strictly biome-aware per map_id, ZERO underwater false triggers!)
	if world.ecology and not world.underwater_active:
		var bn: String = world.ecology.biome_name(player_pos, false)
		if bn != last_biome:
			last_biome = bn
			if world.map_id == world.MapId.PACIFIC:
				if bn == "镜海都会" and not seen_flags.has("visit_city") and active_line.is_empty():
					seen_flags["visit_city"] = true
					say("领航员 · 沈岚", "镜海塔台", "6ef4e8", "欢迎来到镜海都会！穿过滨海大道就是游艇港与咖啡露台，陈澜船长在那等你。", 5.2)
				elif bn == "丹枫秋谷" and not seen_flags.has("visit_maple") and active_line.is_empty():
					seen_flags["visit_maple"] = true
					say("研究员 · 林溪", "风铃湾观测点", "a6f082", "你进入丹枫秋谷了——湖畔红枫林间藏着加密暗盒，沿着木栈桥就能找到它。", 5.0)
				elif bn == "霜冠雪山" and not seen_flags.has("visit_snow") and active_line.is_empty():
					seen_flags["visit_snow"] = true
					say("领航员 · 沈岚", "镜海塔台", "6ef4e8", "进入霜冠高海拔雪岭，气温骤降。气象站黑匣子就在冰瀑旁边的雪松林里。", 5.0)
			elif world.map_id == world.MapId.DESERT and bn == "炽阳沙海" and not seen_flags.has("visit_desert") and active_line.is_empty():
				seen_flags["visit_desert"] = true
				say("领航员 · 沈岚", "沙海轨道站", "ffbe62", "已抵达赤沙古国！沙暴期间顺风滑翔可大幅提速，前方峡谷跳台随时可以冲刺飞跃。", 5.2)
			elif world.map_id == world.MapId.FROST and bn == "极光雪原" and not seen_flags.has("visit_frost") and active_line.is_empty():
				seen_flags["visit_frost"] = true
				say("领航员 · 沈岚", "霜镜前哨", "8ce8ff", "欢迎来到霜渊极境！冰原路面附着力偏低，过弯时可以尽情拉出长距离极地漂移。", 5.2)

	# In-Car FM Radio DJ Bulletins (real looping stereo FM tracks crossfaded natively in sound.gd!)
	if driving and radio_index < 3 and sound_ref:
		radio_dj_timer -= dt
		if radio_dj_timer <= 0.0 and active_line.is_empty():
			radio_dj_timer = 32.0
			if radio_index == 0:
				say("FM 98.4 · 风铃海岸", "午后慢电台", "6ef4e8", "正在收听风铃海岸 Lo-Fi：窗外是 24°C 的太平洋海风，愿这杯冰美式陪你开完下一段山海弯道。", 5.2)
			elif radio_index == 1:
				say("FM 104.2 · 镜海夜航", "DJ 陆明", "ffbe62", "这里是镜海夜航 Synthwave！致敬所有把赤隼开进霓虹海风里的夜行者——下一首继续加速！", 5.2)
			elif radio_index == 2:
				var wname: String = world.WEATHER_NAMES[world.weather]
				say("FM 88.8 · 环岛路况", "太平洋气象台", "9ae0ff", "环海公路全线畅通，当前天象「%s」，近海游艇港与风铃湾咖啡亭 24 小时照常营业。" % wname, 5.4)
