extends Node3D

# ==============================================================================
# 《风屿暗潮 · SKYWAKE CHRONICLES》
# GTA-Style Lived-In Open World, Coastal Highway Traffic, 5-Chapter Narrative,
# Encrypted Field Terminals, Waterfront Cafés & In-Car FM Radio System.
# ==============================================================================

const SUPERCAR_SCENE = preload("res://assets/vehicles/supercar.glb")
const StoryVignettesBuilder = preload("res://games/skywake/story_vignettes_builder.gd")
const StoryHighwayBuilder = preload("res://games/skywake/story_highway_builder.gd")
const SEDAN_SCENE = preload("res://assets/world/traffic_sedan.glb")
const SUV_SCENE = preload("res://assets/world/coastal_suv.glb")
const YACHT_SCENE = preload("res://assets/world/yacht_cruiser.glb")
const SKIFF_SCENE = preload("res://assets/world/fishing_boat.glb")
const SPEED_CAMERA_SCENE = preload("res://assets/props/speed_camera_pro.glb")
const TAXI_SIGN_SCENE = preload("res://assets/props/taxi_sign_pro.glb")
const PERGOLA_SCENE = preload("res://assets/props/cafe_pergola_pro.glb")
const OVERLOOK_DECK_SCENE = preload("res://assets/props/overlook_deck_pro.glb")
const NPC_SCENES = [
	preload("res://assets/chars/muyu_pro.glb"),
	preload("res://assets/chars/lingfeng_pro.glb"),
	preload("res://assets/chars/lingfeng_pro.glb"),
	preload("res://assets/chars/muyu_pro.glb"),
]
const ANIME_SHADER = preload("res://shaders/anime_char.gdshader")
const ANIME_OPAQUE_SHADER = preload("res://shaders/anime_char_opaque.gdshader")
static var _boat_mats := {}

static func clear_caches():
	_boat_mats.clear()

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

const FTUE_STEPS = [
	{"title": "驰骋风岛", "goal": "驾驶赤隼 GT 或展开滑翔翼", "mob": "点上车驾驶赤隼 GT 或跳起滑翔"},
	{"title": "锋芒初试", "goal": "连击/弹反或击败 1 名守卫", "mob": "连击/弹反或击败 1 名守卫"},
	{"title": "万物交互", "goal": "拾取风晶或施放念力/时间静止", "mob": "拾取风晶或点念力/时间静止"},
	{"title": "风塔共鸣", "goal": "点亮任意 1 座风塔", "mob": "前往发光风塔并点交互共鸣"},
	{"title": "工坊强化", "goal": "按 Z 进入改装工坊升级/换核心", "mob": "点顶部「工坊」升级或切换核心"},
]

const CAR_PAINTS = ["e8eef4", "d9342a", "1894a6", "d8a846", "223856", "e06c48", "1e9e74", "7c8c9c"]

var world: Node3D
var art
var time := 0.0
var rng := RandomNumberGenerator.new()

# Living Highway Traffic (16 vehicles cruising the full 8.97km coastal loop in 2 lanes!)
var highway_cars: Array[Dictionary] = []
var _hw_head_mat: StandardMaterial3D = null
var _hw_tail_cruise_mat: StandardMaterial3D = null
var _hw_tail_brake_mat: StandardMaterial3D = null
var boats: Array[Dictionary] = []
var story_npcs: Array[Dictionary] = []
var terminals: Array[Dictionary] = []
var cafes: Array[Dictionary] = []
var vending_kiosks: Array[Dictionary] = []
var prop_colliders: Array[Dictionary] = []
var piers: Array[Dictionary] = []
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
var progress_ref = null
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
var ftue_mask := 0
var _ftue_inited := false


func setup(island_ref: Node3D):
	world = island_ref
	art = world.art
	name = "SkywakeStoryWorld"
	rng.seed = 909421
	prop_colliders.clear()
	piers.clear()
	vending_kiosks.clear()
	_build_lived_in_vignettes()
	_build_highway_landmarks()
	_build_speed_traps()
	_build_highway_traffic()
	# Distance-cull off-horizon StoryWorld vignettes, NPCs & highway cars (shaves hundreds of distant MeshInstance3D draw calls!)
	var is_gles3 := RenderingServer.get_current_rendering_method() == "gl_compatibility"
	for mi_n in find_children("*", "MeshInstance3D", true, false):
		var mi := mi_n as MeshInstance3D
		if not mi: continue
		var aabb_sz := mi.get_aabb().size.length()
		if mi.visibility_range_end <= 0.0:
			mi.visibility_range_end = (95.0 if aabb_sz < 14.0 else 280.0) if is_gles3 else (260.0 if aabb_sz < 14.0 else 560.0)
		if is_gles3:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif aabb_sz < 8.0:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func _add_collider(xz: Vector2, half: Vector2, yaw: float, base_y: float, height_m: float, label := ""):
	prop_colliders.append({
		"xz": xz, "half": half, "yaw": yaw,
		"base_y": base_y, "top_y": base_y + height_m,
		"bound": half.length(), "label": label,
	})

func _register_pier(shore_p: Vector2, dir: Vector2, yaw: float, deck_y: float, length_m := 18.1, half_w := 2.34):
	var center := shore_p + dir * (length_m * 0.5)
	var ramp_len := 4.4
	var ramp_end := shore_p - dir * ramp_len
	var ramp_gy: float = float(world.height(ramp_end))
	piers.append({"xz": center, "half": Vector2(half_w, length_m * 0.5), "yaw": yaw, "deck_y": deck_y, "bound": Vector2(half_w, length_m * 0.5 + ramp_len).length() + 0.8, "shore_p": shore_p, "dir": dir, "ramp_len": ramp_len, "ramp_gy": ramp_gy})
	# Solid under-deck pilings & timber beam collider (prevents swimmers/camera/bullets clipping sideways through piers!)
	_add_collider(center, Vector2(half_w, length_m * 0.5), yaw, world.SEA - 6.0, (deck_y - 0.18) - (world.SEA - 6.0), "港湾木栈桥桩基")
	# Visual sloped timber shore entry gangway connecting beach seamlessly up to deck_y (ZERO 0.77m-1.41m sheer drop!)
	var r_mid_xz := shore_p - dir * (ramp_len * 0.5)
	var r_bot_y := minf(ramp_gy - 0.12, deck_y - 0.20)
	var r_pitch := atan2(deck_y - r_bot_y, ramp_len)
	art.stamp("box", Vector3(r_mid_xz.x, (deck_y + r_bot_y) * 0.5 - 0.14, r_mid_xz.y), Vector3(half_w * 1.92, 0.28, ramp_len + 0.45), "7c5c3e", Vector3(r_pitch, yaw, 0.0))

func _register_deck(center: Vector2, half: Vector2, yaw: float, deck_y: float):
	piers.append({"xz": center, "half": half, "yaw": yaw, "deck_y": deck_y, "bound": half.length() + 0.5})

func pier_floor_height(xz: Vector2, alt: float) -> float:
	if not visible: return -INF
	var best := -INF
	for pr in piers:
		var c_xz: Vector2 = pr.xz
		var dy: float = float(pr.deck_y)
		if alt < dy - 2.2 or alt > dy + 12.0: continue
		var max_r: float = float(pr.bound)
		if xz.distance_squared_to(c_xz) > max_r * max_r: continue
		var d := xz - c_xz
		var yv: float = float(pr.yaw)
		var ca := cos(yv); var sa := sin(yv)
		var lx := d.x * ca - d.y * sa
		var lz := d.x * sa + d.y * ca
		var h: Vector2 = pr.half
		if absf(lx) <= h.x + 0.15 and absf(lz) <= h.y + 0.15 and alt >= dy - 0.55:
			best = maxf(best, dy)
		elif pr.has("shore_p"):
			var rel_s := xz - (pr.shore_p as Vector2)
			var rdir: Vector2 = pr.dir
			var along_r := -rel_s.dot(rdir)
			var rlen: float = float(pr.ramp_len)
			if along_r >= -0.35 and along_r <= rlen + 0.35:
				var rright := Vector2(-rdir.y, rdir.x)
				if absf(rel_s.dot(rright)) <= h.x + 0.18:
					var rt := clampf(along_r / rlen, 0.0, 1.0)
					var ry := lerpf(dy, float(pr.ramp_gy), rt)
					if alt >= ry - 0.65:
						best = maxf(best, ry)
	return best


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
	l.distance_fade_enabled = true
	l.distance_fade_begin = 65.0
	l.distance_fade_length = 22.0
	l.visible = false
	add_child(l)
	world_lights.append(l)


func _landscape_hub(center_xz: Vector2, inner_r: float, outer_r: float, count := 14, include_shore_rocks := false, avoid_pts: Array = []):
	StoryVignettesBuilder.landscape_hub(self, center_xz, inner_r, outer_r, count, include_shore_rocks, avoid_pts)


func _spawn_boat(scene: PackedScene, pos_xz: Vector2, yaw: float, scale_v := 1.0, is_yacht := true):
	StoryVignettesBuilder.spawn_boat(self, scene, pos_xz, yaw, scale_v, is_yacht)


func _spawn_story_npc(title: String, role_tag: String, accent: String, p_xz: Vector2, yaw: float, model_idx: int, suit_tint: Color, lines: Array, height_override := INF):
	var h: float = height_override if height_override < 9999.0 else world.height(p_xz)
	var p_clear := resolve_prop_collision(p_xz, h, 1.05)
	if bool(p_clear.hit):
		p_xz = p_clear.pos
		if height_override >= 9999.0:
			h = world.height(p_xz)
	var pos := Vector3(p_xz.x, h, p_xz.y)
	var root_n := Node3D.new()
	root_n.position = pos
	root_n.rotation.y = yaw
	var inst := NPC_SCENES[model_idx % NPC_SCENES.size()].instantiate() as Node3D
	# Normalize muyu_pro.glb (indices 0 & 3 in NPC_SCENES!) to true 0.965 parity scale with lingfeng_pro.glb!
	if (model_idx % 4) in [0, 3]:
		inst.scale = Vector3.ONE * 0.965
	root_n.add_child(inst)
	for mi_n in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := mi_n as MeshInstance3D
		if not mi or not mi.mesh:
			continue
		var mln := mi.name.to_lower()
		if "skywake" in mln or "aero" in mln:
			mi.visible = false
			continue
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		mi.visibility_range_end = 22.0 if "face" in mln else 76.0
		for s in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(s)
			if mat is StandardMaterial3D:
				var src_m := mat as StandardMaterial3D
				var mlow := src_m.resource_name.to_lower()
				var sm := ShaderMaterial.new()
				sm.resource_name = src_m.resource_name
				var use_a := src_m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or "lash" in mlow or "brow" in mlow or "eyeline" in mlow or "highlight" in mlow or "extra" in mlow or "hair" in mlow
				sm.shader = ANIME_SHADER if use_a else ANIME_OPAQUE_SHADER
				sm.set_shader_parameter("has_tex", src_m.albedo_texture != null)
				if src_m.albedo_texture: sm.set_shader_parameter("albedo_tex", src_m.albedo_texture)
				if use_a: sm.set_shader_parameter("use_alpha", true)
				var tint := src_m.albedo_color
				var mtype := 0
				if "eye" in mlow or "highlight" in mlow: mtype = 3
				elif "hair" in mlow:
					mtype = 2
					var h_pal: Array[Color] = [Color(1.06, 0.88, 0.78), Color(0.84, 0.76, 0.68), Color(0.76, 0.86, 1.02), Color(1.08, 0.78, 0.96)]
					tint = tint * h_pal[model_idx % h_pal.size()]
				elif "skin" in mlow or "face" in mlow or "body" in mlow: mtype = 1
				else:
					var s_pal: Array[Color] = [Color(1.08, 0.84, 0.64), Color(1.06, 0.76, 0.46), Color(0.54, 0.74, 1.04), Color(0.96, 0.62, 1.08)]
					tint = tint * (suit_tint if suit_tint != Color.WHITE else s_pal[model_idx % s_pal.size()])
				sm.set_shader_parameter("albedo_tint", tint)
				sm.set_shader_parameter("mat_type", mtype)
				sm.set_shader_parameter("rough_val", 0.14 if mtype == 3 else (0.44 if mtype == 2 else 0.62))
				sm.set_shader_parameter("rim_strength", 0.36 if mtype == 2 else 0.24)
				mi.set_surface_override_material(s, sm)
	# Hide hero thruster pack on civilian Story NPCs & activate real skeletal Idle AnimationPlayer!
	for mi_n in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := mi_n as MeshInstance3D
		if mi and ("skywake" in mi.name.to_lower() or "aero" in mi.name.to_lower()):
			mi.visible = false
	var ph := rng.randf() * TAU
	var ap: AnimationPlayer = null
	var skel: Skeleton3D = null
	var skels := inst.find_children("*", "Skeleton3D", true, false)
	if not skels.is_empty(): skel = skels[0] as Skeleton3D
	var aps := inst.find_children("*", "AnimationPlayer", true, false)
	if not aps.is_empty():
		ap = aps[0] as AnimationPlayer
		ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		for aname in ap.get_animation_list():
			if "idle" in String(aname).to_lower():
				var anim := ap.get_animation(aname)
				if anim: anim.loop_mode = Animation.LOOP_LINEAR
				ap.play(aname)
				ap.advance(fmod(ph, 1.5))
				break
	add_child(root_n)
	story_npcs.append({
		"node": root_n, "inst": inst, "ap": ap, "skel": skel,
		"arm_r": skel.find_bone("J_Bip_R_UpperArm") if skel else -1,
		"elb_r": skel.find_bone("J_Bip_R_LowerArm") if skel else -1,
		"arm_l": skel.find_bone("J_Bip_L_UpperArm") if skel else -1,
		"elb_l": skel.find_bone("J_Bip_L_LowerArm") if skel else -1,
		"head_b": skel.find_bone("J_Bip_C_Head") if skel else -1,
		"pos": pos,
		"base_y": pos.y,
		"yaw": yaw,
		"phase": ph,
		"parry_t": 0.0,
		"greet_t": 0.0,
		"strike_count": 0,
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
	art.stamp_glb("story_terminal", pos, Vector3.ONE, Vector3(0.0, yaw, 0.0), 380.0, false)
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
	StoryVignettesBuilder.build_lived_in_vignettes(self)


func _build_highway_landmarks():
	StoryHighwayBuilder.build_highway_landmarks(self)


func _build_speed_traps():
	StoryHighwayBuilder.build_speed_traps(self)


func _prepare_hw_parts(scene: PackedScene) -> Array:
	return StoryHighwayBuilder.prepare_hw_parts(self, scene)


func _build_highway_traffic():
	StoryHighwayBuilder.build_highway_traffic(self)


# ==============================================================================
# GTA-Style Comms Dialogue, Chapter Banners, Car Radio & Interactive Prompts
# ==============================================================================
func say(speaker: String, role: String, accent: String, text_str: String, dur := 5.0, origin := Vector3.INF, ctx := "world"):
	# Keep ambient queue concise (max 2) so old driving/gliding chatter never backlogs 15s into interiors/ocean!
	if comms_queue.size() >= 2 and ctx in ["world", "drive", "glide"]:
		comms_queue.pop_front()
	comms_queue.append({
		"speaker": speaker,
		"role": role,
		"accent": Color(accent),
		"text": text_str,
		"dur": dur,
		"origin": origin,
		"ctx": ctx,
	})


func clear_ambient_line():
	var ambient_prefixes := ["领航员", "FM ", "机械师", "研究员", "游艇船长", "匿名频道"]
	if not active_line.is_empty() and String(active_line.get("ctx", "world")) != "story":
		var spk: String = String(active_line.get("speaker", ""))
		for pf in ambient_prefixes:
			if spk.begins_with(pf):
				active_line = {}
				line_timer = 0.0
				break
	for qi in range(comms_queue.size() - 1, -1, -1):
		if String(comms_queue[qi].get("ctx", "world")) == "story": continue
		var spk_q: String = String(comms_queue[qi].get("speaker", ""))
		for pf in ambient_prefixes:
			if spk_q.begins_with(pf):
				comms_queue.remove_at(qi)
				break


func clear_police_lines():
	if not active_line.is_empty() and String(active_line.get("speaker", "")).begins_with("镜海治安"):
		active_line = {}
		line_timer = 0.0
	for qi in range(comms_queue.size() - 1, -1, -1):
		if String(comms_queue[qi].get("speaker", "")).begins_with("镜海治安"):
			comms_queue.remove_at(qi)


func ftue_active_index() -> int:
	if ftue_mask == 31:
		return -1
	for i in FTUE_STEPS.size():
		if (ftue_mask & (1 << i)) == 0:
			return i
	return -1

func ftue_done_count() -> int:
	var n := 0
	for i in FTUE_STEPS.size():
		if (ftue_mask & (1 << i)) != 0:
			n += 1
	return n

func tick_ftue(g: Node) -> int:
	if g == null:
		return -1
	if not _ftue_inited:
		_ftue_inited = true
		if g.progress != null:
			if g.progress.lit.size() >= 2:
				ftue_mask = 31
				return -1
			if g.progress.shards.size() >= 1: ftue_mask |= 4
			if g.progress.lit.size() >= 1: ftue_mask |= 8
			if g.progress.weapon_tiers.size() >= 1 or int(g.progress.core_build) > 0: ftue_mask |= 16
	if ftue_mask == 31:
		return -1
	var checks := [
		bool(g.driving) or bool(g.gliding),
		(g.duel != null and (int(g.duel.defeated) >= 1 or int(g.duel.streak) >= 2)) or float(g.counter_ready) > 0.0,
		(g.progress != null and g.progress.shards.size() >= 1) or (g.chemistry != null and (int(g.chemistry.grabbed_idx) >= 0 or int(g.chemistry.stasis_idx) >= 0)),
		g.progress != null and g.progress.lit.size() >= 1,
		int(g.mode) == int(g.Mode.GARAGE) or (g.progress != null and (g.progress.weapon_tiers.size() >= 1 or int(g.progress.core_build) > 0)),
	]
	for si in FTUE_STEPS.size():
		var bit := 1 << si
		if (ftue_mask & bit) == 0 and bool(checks[si]):
			ftue_mask |= bit
			var st: Dictionary = FTUE_STEPS[si]
			if g.has_method("award_credits"):
				g.award_credits(50, "新手引导 · " + String(st.title), true, Color("6ef8ff"))
			if g.sound:
				g.sound.play("ftue_step", -8.5, 1.0 + float(si) * 0.04)
			if ftue_mask == 31:
				if g.has_method("award_credits"):
					g.award_credits(100, "风屿启航全达成", true, Color("ffdc86"))
				if g.sound:
					g.sound.play_voice("vo_ftue_done", -4.0, 4.0, true)
	return ftue_active_index()

func hydrate_progress(prog):
	progress_ref = prog
	if prog == null: return
	chapter = clampi(int(prog.story_chapter), 0, CHAPTERS.size() - 1)
	for t in terminals:
		var tid: int = int(t.get("id", -1))
		if tid in prog.terminals_used:
			t.used = true
			if is_instance_valid(t.get("holo")):
				(t.holo as Node3D).scale = Vector3(0.45, 0.14, 0.45)

func announce_chapter(idx: int):
	var ci := clampi(idx, 0, CHAPTERS.size() - 1)
	if ci <= chapter and intro_fired:
		return
	chapter = ci
	if progress_ref and int(progress_ref.story_chapter) < ci:
		progress_ref.story_chapter = ci
		progress_ref.save()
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
	return {"pos": hit.pos, "yaw": float(hit.yaw), "paint": String(hit.paint), "label": String(hit.label), "archetype": String(ref.get("archetype", "coupe"))}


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


func camera_blocked(eye: Vector3, rad := 0.26) -> bool:
	if not visible: return false
	var p2 := Vector2(eye.x, eye.z)
	for col in prop_colliders:
		var c_xz: Vector2 = col.xz
		var max_r: float = float(col.bound) + rad + 0.10
		if p2.distance_squared_to(c_xz) > max_r * max_r: continue
		var base_y: float = float(col.base_y)
		var top_y: float = float(col.top_y)
		if eye.y < base_y - 0.25 or eye.y > top_y + 0.18: continue
		if bool(_push_out_obb(p2, c_xz, col.half, float(col.yaw), rad).hit):
			return true
	return false

func resolve_prop_collision(xz: Vector2, alt: float, radius: float) -> Dictionary:
	if not visible: return {"pos": xz, "hit": false, "roof_y": -INF}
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
	if not visible: return {"pos": xz, "hit": false, "roof_y": -INF, "car_pos": Vector3.ZERO, "bubble": ""}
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
						c.speed = float(c.speed) * 0.25
						c["rock_t"] = 0.55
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


func trigger_terminal(idx: int, save_now := true) -> Dictionary:
	if idx < 0 or idx >= terminals.size():
		return {}
	var t: Dictionary = terminals[idx]
	var first_time: bool = not t.used
	t.used = true
	var tid: int = int(t.get("id", idx))
	if progress_ref and tid not in progress_ref.terminals_used:
		progress_ref.terminals_used.append(tid)
		if save_now: progress_ref.save()
	comms_queue.clear()
	active_line = {}
	line_timer = 0.0
	for item in t.dialogue:
		say(item.speaker, item.role, item.accent, item.text, 5.2, Vector3.INF, "story")
	if first_time:
		announce_chapter(maxi(chapter + 1, int(t.chapter_unlock)))
	return {"pos": t.pos, "title": t.title, "first": first_time}


func talk_story_npc(idx: int) -> Dictionary:
	if idx < 0 or idx >= story_npcs.size():
		return {}
	var npc: Dictionary = story_npcs[idx]
	npc.greet_t = 1.6
	var lines: Array = npc.lines
	var txt: String = String(lines[int(npc.cursor) % lines.size()])
	npc.cursor = (int(npc.cursor) + 1) % lines.size()
	comms_queue.clear()
	active_line = {}
	line_timer = 0.0
	say(npc.title, npc.role, npc.accent, txt, 5.2, Vector3(npc.pos), "story")
	return {"pos": npc.pos, "title": npc.title, "text": txt}

func strike_story_npcs(origin: Vector3, dir: Vector3, reach: float, is_ranged: bool, fx_ref = null, sound_ref = null) -> Dictionary:
	for i in story_npcs.size():
		var npc: Dictionary = story_npcs[i]
		var nd: Node3D = npc.node
		if not is_instance_valid(nd) or not nd.visible: continue
		var mid := nd.position + Vector3.UP * 1.1
		var hit := false
		if is_ranged:
			var ray := mid - origin
			var depth := ray.dot(dir)
			if depth > 0.4 and depth < reach and (ray - dir * depth).length() < 0.72:
				hit = true
		else:
			var off := mid - origin
			var flat := Vector2(off.x, off.z)
			if off.length() <= reach + 0.7 and (flat.length_squared() < 0.04 or flat.normalized().dot(Vector2(dir.x, dir.z).normalized()) > -0.15):
				hit = true
		if hit:
			npc.parry_t = 0.85
			npc.strike_count = int(npc.strike_count) + 1
			var to_p := Vector2(origin.x - nd.position.x, origin.z - nd.position.z)
			if to_p.length_squared() > 0.04:
				nd.rotation.y = atan2(-to_p.x, -to_p.y)
			if fx_ref:
				fx_ref.pulse(mid, "ffe278", 3.6, Vector3(-dir.x, 0.1, -dir.z).normalized())
				fx_ref.burst_dir(mid, -dir, "ffe278", 18, 1.35, 0.75)
			if sound_ref:
				sound_ref.play("gong", -9.0, 1.65)
			var parry_lines := [
				"风障格挡！手痒了？按 E 找我直接切磋！",
				"身手真凌厉！但别把真招招呼在自己人身上啊！",
				"叮——稳稳接住！想练手的话随时找我开一局！",
			]
			var pline: String = parry_lines[int(npc.strike_count) % parry_lines.size()]
			say(String(npc.title), "风障弹反", "ffe278", pline, 3.8, Vector3(npc.pos))
			return {"hit": true, "pos": mid, "title": String(npc.title), "idx": i, "strikes": int(npc.strike_count)}
	return {"hit": false}

func strike_traffic_cars(origin: Vector3, dir: Vector3, reach: float, is_ranged: bool, fx_ref = null, sound_ref = null) -> Dictionary:
	var all_lists: Array = [highway_cars]
	if world: all_lists.append(world.traffic)
	if world and world.life: all_lists.append(world.life.neon_crew)
	for lst in all_lists:
		for c in lst:
			if float(c.get("hidden_t", 0.0)) > 0.0: continue
			var cn: Node3D = c.node
			if not is_instance_valid(cn) or not cn.visible: continue
			var mid := cn.position + Vector3.UP * 0.75
			var hit := false
			if is_ranged:
				var ray := mid - origin
				var depth := ray.dot(dir)
				if depth > 0.5 and depth < reach and (ray - dir * depth).length() < 1.55:
					hit = true
			else:
				if mid.distance_to(origin) < reach + 1.45:
					hit = true
			if hit:
				if c.has("stopped_t"): c.stopped_t = maxf(float(c.stopped_t), 3.6)
				c["rock_t"] = 0.65
				if c.has("bubble"):
					c.bubble = "喂！！别砸我的新车！" if int(c.get("hits", 0)) % 2 == 0 else "漆刮花了你赔啊！！"
					c.bubble_t = 3.8
				c["hits"] = int(c.get("hits", 0)) + 1
				if fx_ref:
					fx_ref.burst_dir(mid, -dir, "ffcf64", 16, 1.25, 0.80)
				if sound_ref:
					sound_ref.play("break", -13.0, rng.randf_range(0.95, 1.22))
					sound_ref.play("horn", -14.0, rng.randf_range(0.88, 1.12))
				return {"hit": true, "pos": mid}
	return {"hit": false}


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
		say("领航员 · 沈岚", "镜海塔台", "6ef4e8", "%s 共鸣重启成功！环海公路频段已解锁，下一站追踪指向丹枫渡。" % site_name, 5.4, Vector3.INF, "story")
	elif lit_count == 2:
		announce_chapter(maxi(chapter, 2))
		say("匿名频道 · ZERO", "轨道环残响", "ff8a6b", "两座风塔恢复了脉冲……海底潮汐压力下降了 14%。继续前进，行者。", 5.4, Vector3.INF, "story")
	elif lit_count == 4:
		announce_chapter(maxi(chapter, 3))
		say("机械师 · 阿哲", "赤隼车库", "ffbe62", "全岛四座塔光柱冲天啦！我们在咖啡亭屋顶都看得清清楚楚！", 5.2, Vector3.INF, "story")
	elif lit_count >= 5:
		announce_chapter(4)
		say("领航员 · 沈岚", "镜海塔台", "6ef4e8", "五塔谐振就绪！垂星圣殿的轨道屏障已打开，全频道为你护航——去完成苍穹唤醒！", 6.0, Vector3.INF, "story")


func tick(dt: float, player_pos: Vector3, player_speed: float, driving: bool, gliding: bool, in_play: bool, sound_ref = null):
	if not visible: return
	time += dt
	var total: float = world.track.get_baked_length()

	# 1. Animate Gently Bobbing Luxury Yachts & Harbor Fishing Skiffs (distance-culled)
	for b in boats:
		var node: Node3D = b.node
		if player_pos.distance_squared_to(node.position) > 260.0 * 260.0: continue
		var ph: float = b.phase + time * 1.15
		node.position.y = float(b.base_y) + sin(ph) * float(b.amp)
		node.rotation.x = sin(ph * 0.85) * 0.025
		node.rotation.z = cos(ph * 0.72) * 0.032

	# 2. Spin Terminal Holo Rings & Smooth Dusk/Midnight Warm Lights (stays lit ALL night, off at high noon!)
	var night_glow := clampf((1.0 - world.light_level) + world.twilight * 0.55, 0.0, 1.45)
	for t in terminals:
		var h: Node3D = t.holo
		if is_instance_valid(h) and player_pos.distance_squared_to(t.pos) < 240.0 * 240.0:
			h.rotation.y += dt * (2.4 if not t.used else 0.9)
			h.position.y = t.pos.y + 3.45 + sin(time * 2.6 + float(t.id)) * 0.14
	var wl_vis := night_glow > 0.03
	for l in world_lights:
		l.visible = wl_vis
		if wl_vis:
			l.light_energy = night_glow * 1.35

	# 2b. Living Skeletal Story NPCs (real Idle animation + player greeting wave + Wind-Barrier Parry guard!)
	for npc in story_npcs:
		var nd: Node3D = npc.node
		if not is_instance_valid(nd):
			continue
		var dp: Vector3 = player_pos - nd.position
		var dist_sq := dp.length_squared()
		npc.parry_t = maxf(0.0, float(npc.parry_t) - dt)
		npc.greet_t = maxf(0.0, float(npc.greet_t) - dt)
		var target_yaw: float = float(npc.yaw)
		if dist_sq < 81.0:
			target_yaw = atan2(-dp.x, -dp.z)
		nd.rotation.y = lerp_angle(nd.rotation.y, target_yaw, minf(1.0, dt * 4.5))
		var ap: AnimationPlayer = npc.get("ap", null)
		var skel: Skeleton3D = npc.get("skel", null)
		if ap and dist_sq < 4200.0:
			ap.advance(dt)
			if skel:
				var pw := clampf(float(npc.parry_t) * 1.5, 0.0, 1.0)
				var gw := sin(clampf(float(npc.greet_t) / 1.6, 0.0, 1.0) * PI)
				var ar: int = int(npc.get("arm_r", -1)); var er: int = int(npc.get("elb_r", -1))
				var al: int = int(npc.get("arm_l", -1)); var el: int = int(npc.get("elb_l", -1))
				if pw > 0.05:
					# Crossed-forearm wind-barrier parry stance!
					if ar >= 0: skel.set_bone_pose_rotation(ar, skel.get_bone_pose_rotation(ar).slerp(Quaternion.from_euler(Vector3(0.32, 0.85, -0.45)), pw * 0.9))
					if er >= 0: skel.set_bone_pose_rotation(er, skel.get_bone_pose_rotation(er).slerp(Quaternion.from_euler(Vector3(0.0, 1.48, 0.0)), pw * 0.9))
					if al >= 0: skel.set_bone_pose_rotation(al, skel.get_bone_pose_rotation(al).slerp(Quaternion.from_euler(Vector3(0.28, -0.78, 0.42)), pw * 0.9))
					if el >= 0: skel.set_bone_pose_rotation(el, skel.get_bone_pose_rotation(el).slerp(Quaternion.from_euler(Vector3(0.0, -1.42, 0.0)), pw * 0.9))
				elif gw > 0.05:
					# Warm, natural barista welcome wave: relaxed upper arm (-0.28 Z, NOT 90-deg T-pose!) + elbow bent cleanly UPWARD (+1.72 Z) for cheerful raised palm wave!
					var w_hold := clampf(sin(clampf(float(npc.greet_t) / 1.6, 0.0, 1.0) * PI) * 2.2, 0.0, 1.0)
					var w_osc := sin(time * 8.5 + float(npc.phase)) * 0.14
					if ar >= 0: skel.set_bone_pose_rotation(ar, skel.get_bone_pose_rotation(ar).slerp(Quaternion.from_euler(Vector3(0.18, 0.24, -0.26 + w_osc)), w_hold * 0.94))
					if er >= 0: skel.set_bone_pose_rotation(er, skel.get_bone_pose_rotation(er).slerp(Quaternion.from_euler(Vector3(0.0, 0.36, 1.72 + w_osc * 0.25)), w_hold * 0.94))
					if al >= 0: skel.set_bone_pose_rotation(al, skel.get_bone_pose_rotation(al).slerp(Quaternion.from_euler(Vector3(0.12, -0.14, 1.08)), w_hold * 0.78))
					if el >= 0: skel.set_bone_pose_rotation(el, skel.get_bone_pose_rotation(el).slerp(Quaternion.from_euler(Vector3(0.0, -0.45, 0.0)), w_hold * 0.78))
				else:
					# Natural relaxed idle elbow bend (prevents mannequin straight-arm stance!)
					if ar >= 0: skel.set_bone_pose_rotation(ar, skel.get_bone_pose_rotation(ar).slerp(Quaternion.from_euler(Vector3(0.08, 0.06, -1.08)), 0.35))
					if er >= 0: skel.set_bone_pose_rotation(er, skel.get_bone_pose_rotation(er).slerp(Quaternion.from_euler(Vector3(0.0, 0.38, 0.0)), 0.35))
					if al >= 0: skel.set_bone_pose_rotation(al, skel.get_bone_pose_rotation(al).slerp(Quaternion.from_euler(Vector3(0.08, -0.06, 1.08)), 0.35))
					if el >= 0: skel.set_bone_pose_rotation(el, skel.get_bone_pose_rotation(el).slerp(Quaternion.from_euler(Vector3(0.0, -0.38, 0.0)), 0.35))
				var hb: int = int(npc.get("head_b", -1))
				if hb >= 0:
					var want_lk := Quaternion.IDENTITY
					if dist_sq < 225.0:
						var to_lk := (player_pos + Vector3.UP * 1.45) - (nd.global_position + Vector3.UP * 1.48)
						if to_lk.length_squared() > 0.25:
							var loc_lk := nd.global_basis.transposed() * to_lk.normalized()
							if loc_lk.z < 0.42:
								var lk_yaw := clampf(atan2(-loc_lk.x, -loc_lk.z), -0.54, 0.54)
								var lk_pitch := clampf(asin(clampf(loc_lk.y, -0.5, 0.55)), -0.28, 0.38)
								want_lk = Quaternion.from_euler(Vector3(lk_pitch, lk_yaw, 0.0))
					var cur_lk: Quaternion = npc.get("head_q", Quaternion.IDENTITY)
					cur_lk = cur_lk.slerp(want_lk, 1.0 - exp(-dt * 8.0))
					npc["head_q"] = cur_lk
					if absf(cur_lk.w) < 0.9999:
						skel.set_bone_pose_rotation(hb, skel.get_bone_pose_rotation(hb) * cur_lk)
		var inst_n: Node3D = npc.get("inst", null)
		if inst_n:
			var pw2 := sin(clampf(float(npc.parry_t) / 0.85, 0.0, 1.0) * PI)
			inst_n.rotation.x = lerpf(inst_n.rotation.x, 0.16 * pw2, minf(1.0, dt * 12.0))

	# 3. Animate 16 Living Coastal Highway Civilian Cars (2 lanes + polite GTA player yield + dynamic night headlights & brake-light flare!)
	var car_night := clampf(1.0 - world.light_level + world.twilight * 0.65, 0.0, 1.0)
	if _hw_head_mat:
		_hw_head_mat.emission_energy_multiplier = lerpf(0.65, 4.6, car_night)
	if _hw_tail_cruise_mat:
		_hw_tail_cruise_mat.emission_energy_multiplier = lerpf(1.2, 3.3, car_night)
	var p_flat := Vector2(player_pos.x, player_pos.z)
	for c in highway_cars:
		var n: Node3D = c.node
		var rock_z := 0.0
		if float(c.get("rock_t", 0.0)) > 0.0:
			c["rock_t"] = maxf(0.0, float(c["rock_t"]) - dt)
			rock_z = sin(float(c["rock_t"]) * 34.0) * 0.08 * clampf(float(c["rock_t"]) * 2.0, 0.0, 1.0)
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
		var lane_off: float = float(c.get("lane_off", 0.0))
		var pos2: Vector2 = fr.p + fr.right * (float(c.lane) + lane_off)
		var fwd2: Vector2 = fr.fwd * float(c.dir)
		var target_spd: float = float(c.base_speed)
		var want_lane_off := 0.0
		if float(c.stopped_t) > 0.0:
			c.stopped_t = maxf(0.0, float(c.stopped_t) - dt)
			target_spd = 0.0
		else:
			# Multi-Lane Smart Overtaking AI: verify oncoming lane is clear before pulling out to overtake!
			for oc in highway_cars:
				if oc == c or float(oc.hidden_t) > 0.0 or int(oc.dir) != int(c.dir): continue
				var rel_d: float = fposmod((float(oc.dist) - float(c.dist)) * float(c.dir), total)
				if rel_d > 3.5 and rel_d < 26.0 and absf(float(oc.lane) - float(c.lane)) < 1.5 and float(oc.speed) < float(c.base_speed) - 1.5:
					var oncoming_clear := true
					for onc in highway_cars:
						if onc == c or float(onc.hidden_t) > 0.0 or int(onc.dir) == int(c.dir): continue
						var onc_d: float = fposmod((float(onc.dist) - float(c.dist)) * float(c.dir), total)
						if onc_d > -6.0 and onc_d < 52.0:
							oncoming_clear = false; break
					if oncoming_clear:
						want_lane_off = -3.4 * float(c.dir)
						target_spd = float(c.base_speed) * 1.18
						c["overtaking"] = true
					else:
						target_spd = minf(target_spd, float(oc.speed) * 0.92 if rel_d > 10.0 else 0.0)
					break
			# Politely yield & brake if player, parked player car, or police cruiser is right ahead in same lane!
			var to_p := p_flat - pos2
			var ahead := to_p.dot(fwd2)
			var lateral := absf(to_p.dot(fr.right))
			if ahead > -2.0 and ahead < 18.0 and lateral < 4.5 and absf(player_pos.y - n.position.y) < 4.5:
				target_spd = 0.0
			if target_spd > 0.5 and world.has_meta("parked_car_pos"):
				var pc3: Vector3 = world.get_meta("parked_car_pos")
				var to_pc := Vector2(pc3.x, pc3.z) - pos2
				if to_pc.dot(fwd2) > -2.0 and to_pc.dot(fwd2) < 18.0 and absf(to_pc.dot(fr.right)) < 4.4 and absf(pc3.y - n.position.y) < 4.0:
					target_spd = 0.0
		lane_off = move_toward(lane_off, want_lane_off, dt * 3.4)
		c["lane_off"] = lane_off
		if absf(lane_off) < 0.25: c["overtaking"] = false
		c.speed = move_toward(float(c.speed), target_spd, dt * (24.0 if target_spd < 1.0 else 10.0))
		var want_brake := target_spd < 1.0
		if bool(c.get("braking", false)) != want_brake:
			c["braking"] = want_brake
			var bmat: StandardMaterial3D = _hw_tail_brake_mat if want_brake else _hw_tail_cruise_mat
			for tr in c.get("tail_refs", []):
				(tr[0] as MeshInstance3D).set_surface_override_material(int(tr[1]), bmat)
		c.dist = fposmod(float(c.dist) + float(c.dir) * float(c.speed) * dt, total)

		var fr2 := _road_frame(c.dist)
		var np2: Vector2 = fr2.p + fr2.right * (float(c.lane) + lane_off)
		var f2: Vector2 = fr2.fwd * float(c.dir)
		var g_y: float = float(world.height(np2))
		var ref_dy := minf(120.0, maxf(g_y, n.position.y) + 2.5)
		var d_y: float = float(world.deck_height(np2, ref_dy))
		var h_c: float = maxf(g_y, d_y)
		var h_f: float = maxf(float(world.height(np2 + f2 * 2.1)), float(world.deck_height(np2 + f2 * 2.1, ref_dy)))
		var h_r: float = maxf(float(world.height(np2 - f2 * 2.1)), float(world.deck_height(np2 - f2 * 2.1, ref_dy)))
		var h_y: float = maxf(h_c, (h_f + h_r) * 0.5)
		var n_vec: Vector3 = (world.deck_normal(np2, ref_dy) if d_y > g_y - 0.5 else world.slope(np2)).normalized()
		n.position = Vector3(np2.x, h_y + 0.06, np2.y)
		var f_flat := Vector3(f2.x, 0.0, f2.y).normalized()
		var right3 := f_flat.cross(n_vec).normalized()
		var slope_fwd := n_vec.cross(right3).normalized()
		n.basis = Basis(right3, n_vec, -slope_fwd) * Basis(Vector3.BACK, rock_z)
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
		if world.map_id == world.MapId.PACIFIC:
			say("领航员 · 沈岚", "镜海塔台", "6ef4e8", "行者，听得到吗？昨晚全岛六座风塔突然同时静默——你的「赤隼 GT」就停在前方路边。", 5.2)
			say("领航员 · 沈岚", "镜海塔台", "6ef4e8", "顺着风铃坡往下走几步就是海边咖啡亭，林溪在那留了台加密黑匣子；你也可以直接驱车巡游全岛。", 5.6)
		else:
			say("领航员 · 沈岚", "前哨频道", "6ef4e8", "行者，听得到吗？这片秘境的六座风塔同样陷入静默——你的「赤隼 GT」就停在前方路边。", 5.2)
			say("领航员 · 沈岚", "前哨频道", "6ef4e8", "前方观景台留有加密黑匣子，你可以驱车、展翼或开启天象流转自由探索整片大陆。", 5.4)

	# Process Comms Subtitle Queue (auto-evict stale local NPC lines >42m & context-invalid driving/gliding/underwater chatter!)
	if world and world.underwater_active:
		clear_ambient_line()
	if not active_line.is_empty():
		var line_orig: Vector3 = active_line.get("origin", Vector3.INF)
		var lctx: String = String(active_line.get("ctx", "world"))
		if (line_orig.is_finite() and player_pos.distance_to(line_orig) > 42.0) or (lctx == "drive" and not driving) or (lctx == "glide" and not gliding):
			line_timer = minf(line_timer, 0.25)
	if line_timer > 0.0:
		line_timer = maxf(0.0, line_timer - dt)
		if line_timer <= 0.0:
			active_line = {}
	while active_line.is_empty() and not comms_queue.is_empty():
		var cand_line: Dictionary = comms_queue.pop_front()
		var c_orig: Vector3 = cand_line.get("origin", Vector3.INF)
		var c_ctx: String = String(cand_line.get("ctx", "world"))
		if (c_orig.is_finite() and player_pos.distance_to(c_orig) > 42.0) or (c_ctx == "drive" and not driving) or (c_ctx == "glide" and not gliding):
			continue
		active_line = cand_line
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
			say("机械师 · 阿哲", "赤隼车库", "ffbe62", "赤隼点火！按 X 键可以随时切换岛上三个车载电台，按住 Shift 喷射氮气加速！", 5.0, Vector3.INF, "drive")
	_was_driving = driving

	high_speed_cd = maxf(0.0, high_speed_cd - dt)
	if driving and player_speed > 31.0 and high_speed_cd <= 0.0 and not seen_flags.has("speed_110") and active_line.is_empty():
		seen_flags["speed_110"] = true
		high_speed_cd = 90.0
		say("机械师 · 阿哲", "赤隼车库", "ffbe62", "时速破 110 了！这声浪听着真过瘾——注意前面环海弯道和岛民通勤车！", 4.6, Vector3.INF, "drive")

	if gliding and player_pos.y > 55.0 and not seen_flags.has("first_glide") and active_line.is_empty():
		seen_flags["first_glide"] = true
		say("领航员 · 沈岚", "镜海塔台", "6ef4e8", "高空上升气流很稳！展开滑翔翼掠过海湾和瀑布的感觉，永远不会腻吧？", 4.6, Vector3.INF, "glide")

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
				var coast_txt := "正在收听赤沙旅人电台：热浪掠过绯红峡谷，来杯冰镇椰水继续驰骋！" if world.map_id == world.MapId.DESERT else ("正在收听霜渊极境电台：窗外零下九度，车内暖气全开，享受静谧冰原弯道。" if world.map_id == world.MapId.FROST else "正在收听风铃海岸 Lo-Fi：窗外是 24°C 的太平洋海风，愿这杯冰美式陪你开完下一段山海弯道。")
				say("FM 98.4 · 风铃海岸", "午后慢电台", "6ef4e8", coast_txt, 5.2)
			elif radio_index == 1:
				say("FM 104.2 · 镜海夜航", "DJ 陆明", "ffbe62", "这里是镜海夜航 Synthwave！致敬所有把赤隼开进霓虹海风里的夜行者——下一首继续加速！", 5.2)
			elif radio_index == 2:
				var wname: String = world.WEATHER_NAMES[world.weather]
				var area_name := "赤沙古国" if world.map_id == world.MapId.DESERT else ("霜渊极境" if world.map_id == world.MapId.FROST else "风屿群岛")
				say("FM 88.8 · 环岛路况", area_name + "气象台", "9ae0ff", "%s 环线全线畅通，当前天象「%s」，各前哨补给站 24 小时照常营业。" % [area_name, wname], 5.4)
