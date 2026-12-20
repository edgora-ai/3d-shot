extends Node3D

const Art = preload("res://art.gd")
const SEABIRD_SCENE = preload("res://assets/wildlife/seabird_pro.glb")
const CITIZEN_SCENES = [
	preload("res://assets/chars/lingfeng_pro.glb"),
	preload("res://assets/chars/muyu_pro.glb"),
]
const LAMP_SCENE = preload("res://assets/scifi/streetlamp_pro.glb")
const CAR_SCENE = preload("res://assets/vehicles/supercar.glb")
const ANIME_SHADER = preload("res://shaders/anime_char.gdshader")

var world: Node3D
var art: Art
var rng := RandomNumberGenerator.new()
var time := 0.0

# 1. Ground-Perched High-Poly Seabird Flocks (seabird_pro.glb with WingL/WingR!)
var flocks: Array[Dictionary] = []

# 2. High-Poly Skeletal VRM/GLB Strolling Citizens (Idle/Walk/Run mocap + overhead bubbles!)
var citizens: Array[Dictionary] = []
var _cit_mat_cache: Dictionary = {}
var chatter_sound_cd := 0.0
var bird_sound_cd := 0.0
var tree_shake_cd := 0.0

# 3. Interactive Physics-Knockable Roadside Props (Traffic Cones, Café Crates, Beach Barrels!)
var props: Array[Dictionary] = []

# 4. Smashable High-Poly Coastal Streetlamps (streetlamp_pro.glb + Night Lanterns + Electric Sparks!)
var lamps: Array[Dictionary] = []

# 5. Midnight Neon Drift Crew (4 supercar.glb rigs with glowing neon underglow cruising at dusk/night!)
var neon_crew: Array[Dictionary] = []
var _crew_meshes: Array = []

const IDLE_LINES_GENERAL = [
	"今天的海风真舒服，能见度超高啊～",
	"听说有人开着红色超跑冲上了翡翠跨海大桥！",
	"风铃咖啡馆的海盐拿铁今天居然买一送一！",
	"刚才一只海鸥差点叼走我手里的可颂...",
	"抬头看，晴空浮岛上的瀑布在阳光下会发光呢。",
	"这阵子风塔共鸣的声音越来越清脆了。",
	"听说沿着上升气流光柱，滑翔翼能直接飞上天空浮岛！",
	"镜海城晚上的霓虹倒映在湿漉漉的路面上超好看。",
	"周末打算开车过天际大桥，去新空港看飞机起降。",
	"最近岛上来了好多行者，装备一套比一套酷！",
]
const IDLE_LINES_NIGHT = [
	"路灯全亮起来后，海湾夜景简直像电影画面～",
	"小心！镜海午夜霓虹飙车团又在环海高速出动了！",
	"刚才四辆带发光底盘灯的超跑呼啸着漂过去了，声浪好炸！",
	"夜风吹着好凉快，去海边咖啡亭喝杯热拿铁吧～",
	"今晚星光配海面反光，随手一拍都是壁纸级！",
]
const IDLE_LINES_WEATHER = {
	1: ["快看！海湾上空挂起一道巨型彩虹！", "雨过天晴的彩虹配上苍澜瀑布，绝了！"],
	2: ["哇要打雷下大雨了，快找屋檐躲雨！", "这雷声震得地面都在抖，快收衣服！"],
	3: ["天哪快抬头！今晚的极光幕帘太震撼了吧！", "极光下的海面像铺了一层翡翠星星..."],
	4: ["起了好温柔的晨雾，整座岛像水墨画一样。", "晨雾把远处的浮岛藏得若隐若现的，真仙！"],
}
const IDLE_LINES_DESERT = [
	"赤沙古国的风沙吹在脸上暖烘烘的。",
	"绿洲秘潭的水清得能看见沙底，真解暑！",
	"赤红大峡谷的落日是我见过最震撼的景色。",
]
const IDLE_LINES_FROST = [
	"霜渊极境的雪一直在飘，快喝口热可可暖暖！",
	"极光配雪松林，在这里开车漂移肯定超爽！",
	"冰川峡湾的水蓝得像水晶一样，就是太冷了～",
]
const REACT_CAR = [
	"哇！！小心看路啊！！",
	"这超跑声浪吓我一大跳！",
	"哥们慢点飙！差点溅我一身尘！",
	"好帅的法拉利！能不能带我兜一圈？",
]
const REACT_HORN = [
	"按什么喇叭！我这就让路！",
	"哈哈这跑车双音喇叭真带劲！",
	"哇哇哇知道了知道了，大佬先请！",
	"别按啦，把路边海鸥都吓飞了！",
]
const REACT_GUN = [
	"卧槽！别在这儿开火啊！！",
	"快跑！有枪声！找掩体！",
	"救命啊！！别伤及无辜！！",
	"天哪怎么打起来了，快撤！",
]
const REACT_LAMP = [
	"哎呀！！你把海边路灯给撞飞了！！",
	"火花四溅啊！！市政维修队要哭了！！",
	"这车防撞梁也太硬了吧，路灯直接起飞！！",
]
const REACT_HERO = [
	"那就是点亮风塔的行者吧？气场好强！",
	"哇，你背上那套风翼和发光兵器太帅了！",
	"身手好利落！一阵海风似的掠过去了～",
]
const CITIZEN_CHAT_TIPS = [
	"听说镜海广场周围藏着 6 座天际弹射跳台，踩上去能直接飞上摩天楼顶找金色宝箱！",
	"广场喷泉旁边那位「街头车神 · 夜影」正在摆擂台，跟他搭话就能跑镜海霓虹巡回赛！",
	"去咖啡馆或街头自动售货机按 E 买杯「都市特调」，能直接回满状态还送 60 秒疾风加速！",
	"看上路边哪辆跑车直接靠近按 E 就能征用，还会自动同步那辆车的专属炫彩漆面！",
	"镜海都会每个街区的楼顶都不一样，有的建了空中椰林花园，有的还带发光停机坪！",
	"高空展开滑翔翼按住空格就稳稳飘着不掉了，按 Shift 还能俯冲加速穿过空中风环！",
	"晚上镜海的霓虹灯和午夜飙车团会全亮起来，沿着滨海大道兜风超有电影感～",
	"刚才看到一只发光荧光鲸跃出海面，听说点亮的风塔越多，岛上的奇景越丰富！",
]

func setup(island_ref: Node3D):
	world = island_ref
	art = world.art
	name = "LivingWorld"
	rng.seed = 66109
	_build_bird_flocks()
	_build_citizens()
	_build_knockable_props()
	_build_smashable_lamps()
	_build_neon_crew()
	# Aggressive commercial distance culling on LivingWorld props/NPCs/birds/lamps (shaves 280+ off-horizon draw calls!)
	for mi_n in find_children("*", "MeshInstance3D", true, false):
		var mi := mi_n as MeshInstance3D
		if not mi: continue
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if mi.visibility_range_end <= 0.0 or mi.visibility_range_end > 240.0:
			mi.visibility_range_end = 215.0

# ----------------------------------------------------------------------
# 1. High-Poly Sculpted Ground Bird Flocks (seabird_pro.glb + WingL/WingR!)
# ----------------------------------------------------------------------
func _build_bird_flocks():
	var spots := [
		world.START + Vector2(-2.5, -18.5),   # Right on the sunlit Overlook meadow ahead of START!
		world.START + Vector2(21.5, -26.0),   # Beside the highway overlooking Windbell Bay!
		Vector2(-14.0, 558.0),                # Windbell Café seaside terrace!
		Vector2(28.0, 488.0),                 # Coastal road scenic bend
		world.CITY + Vector2(-38.0, 46.0),    # Mirror City central boulevard
		world.CITY + Vector2(52.0, -28.0),    # Mirror City east plaza
		world.CITY + Vector2(-92.0, -72.0),   # Mirror City waterfront
		Vector2(-836.0, 326.0),               # Crimson Maple Ferry pier
		Vector2(1748.0, 178.0),               # Emerald Cross-Sea Bridge approach
		Vector2(2620.0, 195.0),               # Emerald Atoll café beach
	]
	for f_idx in spots.size():
		var center_xz: Vector2 = spots[f_idx]
		var gh: float = world.height(center_xz)
		if gh < world.SEA + 0.6: continue
		var count := 6
		var members: Array[Dictionary] = []
		for bi in count:
			var ang := rng.randf() * TAU
			var rad := rng.randf_range(0.7, 4.4)
			var bxz := center_xz + Vector2(cos(ang), sin(ang)) * rad
			var by: float = world.height(bxz)
			if by < world.SEA + 0.4:
				bxz = center_xz
				by = gh
			var root: Node3D = SEABIRD_SCENE.instantiate()
			root.position = Vector3(bxz.x, by + 0.16, bxz.y)
			root.rotation.y = rng.randf() * TAU
			var sc := rng.randf_range(0.36, 0.48)
			root.scale = Vector3.ONE * sc
			for mi_n in root.find_children("*", "MeshInstance3D", true, false):
				var mi := mi_n as MeshInstance3D
				if mi:
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					mi.visibility_range_end = 92.0
			add_child(root)
			var wl := root.find_child("WingL", true, false) as Node3D
			var wr := root.find_child("WingR", true, false) as Node3D
			if wl:
				wl.rotation = Vector3(0.12, 0.32, 0.72)
			if wr:
				wr.rotation = Vector3(0.12, -0.32, -0.72)
			members.append({
				"node": root, "wl": wl, "wr": wr, "home": Vector3(bxz.x, by + 0.16, bxz.y),
				"pos": Vector3(bxz.x, by + 0.16, bxz.y), "vel": Vector3.ZERO,
				"phase": rng.randf() * TAU, "orbit_a": rng.randf() * TAU, "orbit_r": rng.randf_range(12., 26.),
				"orbit_h": rng.randf_range(11., 24.), "peck_t": rng.randf_range(0.4, 2.5),
			})
		flocks.append({
			"home": Vector3(center_xz.x, gh + 0.2, center_xz.y),
			"state": 0, # 0=perched, 1=startled_scattering, 2=returning
			"timer": 0.0,
			"members": members,
		})

# ----------------------------------------------------------------------
# 2. High-Poly Skeletal VRM/GLB Strolling Citizens (Real Idle/Walk/Run!)
# ----------------------------------------------------------------------
func _build_citizens():
	var roster := [
		# Windbell Overlook & Café District (8 vibrant locals near START!)
		{"name": "阿林", "pos": world.START + Vector2(-15.5, -52.0), "patrol": 10.0, "model": 0, "suit": Color(0.55, 0.86, 1.08), "hair": Color(0.75, 0.85, 1.0)},
		{"name": "小满", "pos": world.START + Vector2(-21.5, -58.5), "patrol": 6.0,  "model": 1, "suit": Color(1.12, 0.76, 0.72), "hair": Color(1.05, 0.85, 0.78)},
		{"name": "老周", "pos": world.START + Vector2(26.0, -30.0),  "patrol": 9.0,  "model": 0, "suit": Color(1.08, 0.88, 0.56), "hair": Color(0.88, 0.86, 0.82)},
		{"name": "悠悠", "pos": world.START + Vector2(-6.5, -24.0),  "patrol": 8.0,  "model": 1, "suit": Color(0.66, 1.04, 0.90), "hair": Color(0.82, 0.96, 1.04)},
		{"name": "晓东", "pos": world.START + Vector2(8.5, -14.0),   "patrol": 7.0,  "model": 0, "suit": Color(0.74, 0.98, 0.84), "hair": Color(0.82, 0.78, 0.72)},
		{"name": "白露", "pos": world.START + Vector2(-12.0, -36.0), "patrol": 8.0,  "model": 1, "suit": Color(1.06, 0.86, 1.08), "hair": Color(0.95, 0.90, 1.02)},
		{"name": "大宇", "pos": world.START + Vector2(16.0, -48.0),  "patrol": 10.0, "model": 0, "suit": Color(1.10, 0.74, 0.58), "hair": Color(0.76, 0.70, 0.66)},
		{"name": "清荷", "pos": Vector2(-28.0, 486.0),               "patrol": 10.0, "model": 1, "suit": Color(0.68, 0.96, 1.10), "hair": Color(0.84, 0.92, 1.0)},
		# Mirror City Central Commercial Plaza & Boulevards (18 bustling metropolitan citizens!)
		{"name": "可欣", "pos": world.CITY + Vector2(-12.0, -10.0),  "patrol": 7.0,  "model": 1, "suit": Color(1.14, 0.82, 0.74), "hair": Color(1.04, 0.88, 0.82)},
		{"name": "俊豪", "pos": world.CITY + Vector2(12.0, -10.0),   "patrol": 8.0,  "model": 0, "suit": Color(0.56, 0.84, 1.12), "hair": Color(0.74, 0.80, 0.94)},
		{"name": "语嫣", "pos": world.CITY + Vector2(14.0, 14.0),    "patrol": 9.0,  "model": 1, "suit": Color(0.62, 1.08, 0.98), "hair": Color(0.90, 0.96, 1.04)},
		{"name": "辰逸", "pos": world.CITY + Vector2(-15.0, 22.0),   "patrol": 6.5,  "model": 0, "suit": Color(1.08, 0.90, 0.60), "hair": Color(0.86, 0.82, 0.76)},
		{"name": "米娅", "pos": world.CITY + Vector2(16.0, 24.0),    "patrol": 7.0,  "model": 1, "suit": Color(1.12, 0.74, 0.94), "hair": Color(1.06, 0.84, 0.96)},
		{"name": "凯文", "pos": world.CITY + Vector2(-22.0, -13.0),  "patrol": 6.0,  "model": 0, "suit": Color(0.86, 0.92, 1.00), "hair": Color(0.90, 0.94, 0.98)},
		{"name": "若曦", "pos": world.CITY + Vector2(22.0, -13.0),   "patrol": 6.0,  "model": 1, "suit": Color(0.76, 1.06, 0.78), "hair": Color(0.88, 0.94, 0.84)},
		{"name": "梓涵", "pos": world.CITY + Vector2(0.0, 38.0),     "patrol": 14.0, "model": 1, "suit": Color(1.08, 0.78, 0.62), "hair": Color(0.96, 0.82, 0.74)},
		{"name": "浩然", "pos": world.CITY + Vector2(-38.0, 0.0),    "patrol": 14.0, "model": 0, "suit": Color(0.58, 0.92, 1.06), "hair": Color(0.72, 0.86, 0.98)},
		{"name": "沐雪", "pos": world.CITY + Vector2(38.0, 0.0),     "patrol": 14.0, "model": 1, "suit": Color(0.94, 0.78, 1.14), "hair": Color(0.98, 0.88, 1.10)},
		{"name": "宇轩", "pos": world.CITY + Vector2(0.0, -38.0),    "patrol": 14.0, "model": 0, "suit": Color(1.06, 0.84, 0.56), "hair": Color(0.86, 0.78, 0.68)},
		{"name": "阿杰", "pos": world.CITY + Vector2(-42.0, 52.0),   "patrol": 18.0, "model": 0, "suit": Color(0.60, 0.78, 1.10), "hair": Color(0.72, 0.78, 0.92)},
		{"name": "晴子", "pos": world.CITY + Vector2(44.0, 48.0),    "patrol": 18.0, "model": 1, "suit": Color(1.14, 0.78, 0.94), "hair": Color(1.06, 0.82, 0.90)},
		{"name": "明叔", "pos": world.CITY + Vector2(-46.0, -48.0),  "patrol": 16.0, "model": 0, "suit": Color(0.84, 0.90, 0.96), "hair": Color(0.95, 0.96, 0.98)},
		{"name": "思琪", "pos": world.CITY + Vector2(56.0, -52.0),   "patrol": 16.0, "model": 1, "suit": Color(0.60, 1.08, 1.00), "hair": Color(0.88, 0.94, 1.0)},
		{"name": "子轩", "pos": world.CITY + Vector2(8.0, 134.0),    "patrol": 20.0, "model": 0, "suit": Color(1.12, 0.74, 0.52), "hair": Color(0.82, 0.74, 0.68)},
		{"name": "夏沫", "pos": world.CITY + Vector2(-104.0, 12.0),  "patrol": 16.0, "model": 1, "suit": Color(0.92, 0.74, 1.14), "hair": Color(0.96, 0.84, 1.10)},
		{"name": "星河", "pos": world.CITY + Vector2(62.0, -68.0),   "patrol": 12.0, "model": 0, "suit": Color(0.66, 0.98, 1.12), "hair": Color(0.80, 0.94, 1.06)},
		# Outer Scenic Landmarks & Archipelago Hubs (6 citizens!)
		{"name": "阿凯", "pos": Vector2(-832.0, 322.0),              "patrol": 11.0, "model": 0, "suit": Color(1.08, 0.62, 0.54), "hair": Color(0.90, 0.72, 0.64)},
		{"name": "陆远", "pos": Vector2(1742.0, 170.0),              "patrol": 12.0, "model": 0, "suit": Color(1.06, 0.88, 0.54), "hair": Color(0.85, 0.80, 0.74)},
		{"name": "椰子", "pos": Vector2(2628.0, 184.0),              "patrol": 14.0, "model": 1, "suit": Color(1.14, 0.76, 0.62), "hair": Color(1.04, 0.88, 0.72)},
		{"name": "海生", "pos": Vector2(2510.0, -2420.0),            "patrol": 16.0, "model": 0, "suit": Color(0.62, 0.86, 1.08), "hair": Color(0.76, 0.84, 0.94)},
		{"name": "雪见", "pos": Vector2(268.0, 2940.0),              "patrol": 12.0, "model": 1, "suit": Color(1.12, 0.84, 0.96), "hair": Color(1.0, 0.90, 0.98)},
		{"name": "林夕", "pos": Vector2(-972.0, -776.0),             "patrol": 10.0, "model": 1, "suit": Color(0.74, 0.94, 1.12), "hair": Color(0.88, 0.96, 1.04)},
	]
	for idx in roster.size():
		var info: Dictionary = roster[idx]
		var home_xz: Vector2 = info.pos
		var gh: float = world.height(home_xz)
		if gh < world.SEA + 0.8: continue
		var root := art.node(self, Vector3(home_xz.x, gh, home_xz.y))
		var c_shad := art.blob(root, Vector2(0.92, 0.92))
		c_shad.position.y = 0.045
		var m_idx: int = int(info.model) % CITIZEN_SCENES.size()
		var inst: Node3D = CITIZEN_SCENES[m_idx].instantiate()
		root.add_child(inst)
		var suit_tint: Color = info.suit
		var hair_tint: Color = info.hair
		var palette_bucket := idx % 6
		# Apply crisp cel-shaded anime shader using SHARED cached ShaderMaterials (24 shared instead of 448 duplicates!)
		for mi_n in inst.find_children("*", "MeshInstance3D", true, false):
			var mi := mi_n as MeshInstance3D
			if not mi or not mi.mesh: continue
			var nlow := mi.name.to_lower()
			if "skywake" in nlow or "aero" in nlow:
				mi.visible = false
				continue
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = 26.0 if "face" in nlow else 155.0
			for s in mi.mesh.get_surface_count():
				var m := mi.mesh.surface_get_material(s)
				if not m is StandardMaterial3D: continue
				var src_m := m as StandardMaterial3D
				var mlow := src_m.resource_name.to_lower()
				var mtype := 0
				if "eye" in mlow or "highlight" in mlow: mtype = 3
				elif "hair" in mlow: mtype = 2
				elif "skin" in mlow or "face" in mlow or "body" in mlow: mtype = 1
				var ckey := str(m_idx, ":", src_m.resource_name, ":", palette_bucket if (mtype == 0 or mtype == 2) else 0)
				if not _cit_mat_cache.has(ckey):
					var sm := ShaderMaterial.new()
					sm.resource_name = src_m.resource_name
					sm.shader = ANIME_SHADER
					sm.set_shader_parameter("has_tex", src_m.albedo_texture != null)
					if src_m.albedo_texture: sm.set_shader_parameter("albedo_tex", src_m.albedo_texture)
					var use_a := src_m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or "lash" in mlow or "brow" in mlow or "eyeline" in mlow or "highlight" in mlow or "extra" in mlow or "hair" in mlow
					sm.set_shader_parameter("use_alpha", use_a)
					var tint := src_m.albedo_color
					if mtype == 2: tint = tint * hair_tint
					elif mtype == 0: tint = tint * suit_tint
					sm.set_shader_parameter("albedo_tint", tint)
					sm.set_shader_parameter("mat_type", mtype)
					sm.set_shader_parameter("rough_val", 0.14 if mtype == 3 else (0.44 if mtype == 2 else 0.62))
					sm.set_shader_parameter("rim_strength", 0.34 if mtype == 2 else 0.24)
					_cit_mat_cache[ckey] = sm
				mi.set_surface_override_material(s, _cit_mat_cache[ckey])
		var ap: AnimationPlayer = null
		var clips := {"idle": "", "walk": "", "run": ""}
		var aps := inst.find_children("*", "AnimationPlayer", true, false)
		if not aps.is_empty():
			ap = aps[0] as AnimationPlayer
			for aname in ap.get_animation_list():
				var ln := String(aname).to_lower()
				var anim := ap.get_animation(aname)
				if anim: anim.loop_mode = Animation.LOOP_LINEAR
				if "idle" in ln: clips["idle"] = String(aname)
				elif "walk" in ln: clips["walk"] = String(aname)
				elif "run" in ln: clips["run"] = String(aname)
			if not clips["walk"].is_empty():
				ap.play(clips["walk"])
				ap.seek(rng.randf_range(0.0, 1.0), true)
			ap.active = false # Activated automatically when player is within 72m!
		var patrol_dir := Vector2.from_angle(float(idx) * 1.15 + 0.4)
		citizens.append({
			"name": String(info.name),
			"node": root, "inst": inst, "ap": ap, "clips": clips, "cur_clip": "walk",
			"home": home_xz, "pos": home_xz, "dir": patrol_dir, "patrol": float(info.patrol),
			"walk_t": rng.randf() * TAU, "speed": rng.randf_range(1.25, 1.72),
			"state": 0, # 0=stroll, 1=react_startle(hop/sidestep), 2=flee_panic(sprint)
			"react_timer": 0.0, "flee_dir": Vector2.RIGHT, "hop_y": 0.0,
			"bubble": "", "bubble_time": 0.0, "bubble_col": Color("fff7dc"),
			"chat_cd": rng.randf_range(1.2, 5.5),
			"talked": false,
			"tip_idx": idx % CITIZEN_CHAT_TIPS.size(),
		})

# ----------------------------------------------------------------------
# 3. Interactive Physics-Knockable Roadside Props (Cones, Crates, Barrels!)
# ----------------------------------------------------------------------
func _build_knockable_props():
	var spots := [
		{"pos": world.START + Vector2(9.2, -9.5),   "kind": 0},
		{"pos": world.START + Vector2(9.6, -13.0),  "kind": 0},
		{"pos": world.START + Vector2(10.0, -16.5), "kind": 0},
		{"pos": world.START + Vector2(-11.0, -49.5),"kind": 1},
		{"pos": world.START + Vector2(-9.5, -51.2), "kind": 1},
		{"pos": world.START + Vector2(-24.8, -56.0),"kind": 2},
		{"pos": world.START + Vector2(23.5, -21.0), "kind": 0},
		{"pos": world.START + Vector2(24.0, -25.0), "kind": 0},
		{"pos": world.CITY + Vector2(-50.0, 32.0),  "kind": 0},
		{"pos": world.CITY + Vector2(-50.0, 36.0),  "kind": 0},
		{"pos": world.CITY + Vector2(48.0, -18.0),  "kind": 1},
		{"pos": world.CITY + Vector2(50.2, -18.5),  "kind": 1},
		{"pos": world.CITY + Vector2(-12.0, 114.0), "kind": 0},
		{"pos": world.CITY + Vector2(-8.5, 114.0),  "kind": 0},
		{"pos": Vector2(1744.0, 168.0), "kind": 0},
		{"pos": Vector2(1748.0, 168.2), "kind": 0},
		{"pos": Vector2(1752.0, 168.4), "kind": 0},
		{"pos": Vector2(2622.0, 188.0), "kind": 2},
		{"pos": Vector2(2624.5, 190.0), "kind": 2},
		{"pos": Vector2(-834.0, 318.0), "kind": 1},
	]
	for item in spots:
		var p2: Vector2 = item.pos
		var gh: float = world.height(p2)
		if gh < world.SEA + 0.6: continue
		var kind: int = item.kind
		var root := art.node(self, Vector3(p2.x, gh, p2.y))
		if kind == 0:
			var base_m := art.piece(root, "box", Vector3(0., 0.04, 0.), Vector3(0.50, 0.08, 0.50), "262c34")
			var cone_m := art.piece(root, "cone", Vector3(0., 0.42, 0.), Vector3(0.36, 0.78, 0.36), "ff621c")
			var stripe := art.piece(root, "ring", Vector3(0., 0.46, 0.), Vector3(0.24, 0.14, 0.24), "f8fafc", 0.45)
			base_m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			cone_m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			stripe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif kind == 1:
			# Detailed slatted cedar coastal café supply cask with dark iron hoops & wooden lid (ZERO bare tan cardboard cube!)
			var cask := art.piece(root, "tube", Vector3(0., 0.44, 0.), Vector3(0.72, 0.88, 0.72), "7a4e2e")
			var lid := art.piece(root, "tube", Vector3(0., 0.89, 0.), Vector3(0.76, 0.06, 0.76), "5c381f")
			var hoop_lo := art.piece(root, "ring", Vector3(0., 0.22, 0.), Vector3(0.75, 0.10, 0.75), "26303c")
			var hoop_hi := art.piece(root, "ring", Vector3(0., 0.68, 0.), Vector3(0.75, 0.10, 0.75), "26303c")
			var badge := art.piece(root, "box", Vector3(0., 0.46, 0.35), Vector3(0.28, 0.18, 0.05), "4ef4eb", 1.1)
			for p in [cask, lid, hoop_lo, hoop_hi, badge]:
				p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			var bar_m := art.piece(root, "tube", Vector3(0., 0.50, 0.), Vector3(0.62, 0.98, 0.62), "2c8ab8")
			var rim_m := art.piece(root, "ring", Vector3(0., 0.50, 0.), Vector3(0.66, 0.12, 0.66), "ffe07a")
			bar_m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			rim_m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		art.fuse(root)
		props.append({
			"node": root, "kind": kind, "home": Vector3(p2.x, gh, p2.y),
			"pos": Vector3(p2.x, gh, p2.y), "vel": Vector3.ZERO, "rot": Vector3.ZERO, "rvel": Vector3.ZERO,
			"knocked": false, "settle_t": 0.0,
		})

# ----------------------------------------------------------------------
# 4. Smashable High-Poly Coastal Streetlamps (Night Glow + Electric Sparks!)
# ----------------------------------------------------------------------
func _build_smashable_lamps():
	var lamp_spots := [
		{"pos": world.START + Vector2(13.2, -14.5), "yaw": 0.2},   # Overlook turnout highway lamp!
		{"pos": world.START + Vector2(21.5, -34.0), "yaw": 0.35},  # Overlook scenic bend lamp!
		{"pos": world.START + Vector2(-10.5, -45.5),"yaw": -2.4},  # Windbell Café walkway lamp!
		{"pos": Vector2(36.0, 492.0), "yaw": 0.4},
		{"pos": Vector2(54.0, 464.0), "yaw": 0.5},
		{"pos": world.CITY + Vector2(-54.0, 48.0),  "yaw": 0.0},
		{"pos": world.CITY + Vector2(-54.0, 14.0),  "yaw": 0.0},
		{"pos": world.CITY + Vector2(54.0, 48.0),   "yaw": PI},
		{"pos": world.CITY + Vector2(54.0, -24.0),  "yaw": PI},
		{"pos": world.CITY + Vector2(-18.0, 122.0), "yaw": 1.57},
		{"pos": world.CITY + Vector2(22.0, 122.0),  "yaw": 1.57},
		{"pos": Vector2(1736.0, 166.0), "yaw": 1.4},               # Emerald Bridge approach!
		{"pos": Vector2(1756.0, 168.0), "yaw": 1.4},
		{"pos": Vector2(2616.0, 192.0), "yaw": -1.6},              # Emerald Atoll waterfront!
	]
	var halo_sh := Shader.new()
	halo_sh.code = """shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
varying float v_y;
void vertex() {
	v_y = clamp(VERTEX.y / 6.2 + 0.5, 0.0, 1.0);
}
void fragment() {
	float fres = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 2.1);
	float vert = smoothstep(0.0, 0.58, v_y) * (1.0 - smoothstep(0.92, 1.0, v_y));
	ALBEDO = vec3(1.0, 0.86, 0.56);
	ALPHA = fres * vert * 0.24;
}"""
	var hmat := ShaderMaterial.new()
	hmat.shader = halo_sh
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
		if gh < world.SEA + 0.6: continue
		var root := art.node(self, Vector3(p2.x, gh, p2.y))
		root.rotation.y = float(item.yaw)
		var pole: Node3D = LAMP_SCENE.instantiate()
		for mi_n in pole.find_children("*", "MeshInstance3D", true, false):
			var mi := mi_n as MeshInstance3D
			if mi:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.visibility_range_end = 280.0
		root.add_child(pole)
		# Warm golden night lantern bulb + silky volumetric light beam at cantilevered head!
		var bulb := art.piece(root, "orb", Vector3(-2.35, 7.42, 0.0), Vector3(0.56, 0.16, 0.36), "ffe6a4", 4.2)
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
		lamps.append({
			"node": root, "bulb": bulb, "halo": halo,
			"home": Vector3(p2.x, gh, p2.y), "home_yaw": float(item.yaw),
			"pos": Vector3(p2.x, gh, p2.y), "vel": Vector3.ZERO,
			"rot": Vector3(0., float(item.yaw), 0.), "rvel": Vector3.ZERO,
			"broken": false, "settle_t": 0.0,
		})

# ----------------------------------------------------------------------
# 5. Midnight Neon Drift Crew (4 Supercar GLBs + Glowing Underglow @ Night!)
# ----------------------------------------------------------------------
func _build_neon_crew():
	if _crew_meshes.is_empty():
		var tmp: Node3D = CAR_SCENE.instantiate()
		for mi_n in tmp.find_children("*", "MeshInstance3D", true, false):
			var mi := mi_n as MeshInstance3D
			if mi and mi.mesh:
				_crew_meshes.append([mi.name, mi.mesh, mi.position])
		tmp.free()
	var crew_cfg := [
		{"paint": "ff2e88", "neon": "ff3ca8", "dist": 120.0, "lane": -2.4, "spd": 31.5},
		{"paint": "00d4ff", "neon": "4cf6ff", "dist": 102.0, "lane":  2.4, "spd": 31.5},
		{"paint": "ffaa1e", "neon": "ffd652", "dist":  84.0, "lane": -2.4, "spd": 31.5},
		{"paint": "20e078", "neon": "5cffaa", "dist":  66.0, "lane":  2.4, "spd": 31.5},
	]
	var pool_sh := Shader.new()
	pool_sh.code = """shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
uniform vec3 glow_col = vec3(1.0, 0.2, 0.6);
void fragment() {
	vec2 q = (UV - vec2(0.5)) * 2.0;
	float r = length(q);
	float glow = exp(-r * r * 3.2) * (1.0 - smoothstep(0.65, 1.0, r));
	ALBEDO = glow_col;
	ALPHA = glow * 0.58;
}"""
	var pool_mesh := PlaneMesh.new()
	pool_mesh.size = Vector2(3.6, 5.8)
	for cfg in crew_cfg:
		var car_root := art.node(self)
		var paint_mat := art.paint(String(cfg.paint), 0., "lacquer")
		for entry in _crew_meshes:
			var part := MeshInstance3D.new()
			part.mesh = entry[1]
			part.position = entry[2]
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			part.visibility_range_end = 420.0
			var pname := String(entry[0]).to_lower()
			if "body" in pname or "paint" in pname or "hood" in pname or "door" in pname or "fender" in pname:
				part.material_override = paint_mat
			car_root.add_child(part)
		# Glowing Neon Underglow Strip + Radial Asphalt Underglow Pool + Headlights & Tail Bar!
		var ncol := String(cfg.neon)
		var under_l := art.piece(car_root, "box", Vector3(-0.92, 0.16, 0.0), Vector3(0.08, 0.06, 3.2), ncol, 4.2)
		var under_r := art.piece(car_root, "box", Vector3( 0.92, 0.16, 0.0), Vector3(0.08, 0.06, 3.2), ncol, 4.2)
		var under_f := art.piece(car_root, "box", Vector3(0.0, 0.18, -1.95), Vector3(1.72, 0.06, 0.08), ncol, 4.2)
		var tail_bar := art.piece(car_root, "box", Vector3(0.0, 0.72, 2.08), Vector3(1.66, 0.09, 0.08), "ff2a3a", 4.6)
		var hl_l := art.piece(car_root, "orb", Vector3(-0.68, 0.64, -2.06), Vector3(0.24, 0.14, 0.18), "eefaff", 4.5)
		var hl_r := art.piece(car_root, "orb", Vector3( 0.68, 0.64, -2.06), Vector3(0.24, 0.14, 0.18), "eefaff", 4.5)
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
		neon_crew.append({
			"node": car_root, "dist": float(cfg.dist), "lane": float(cfg.lane),
			"spd": float(cfg.spd), "neon": ncol,
		})

# ----------------------------------------------------------------------
# Tree Foliage / Blossom / Snow Shower on Bullet / Slash / Blast Hits!
# ----------------------------------------------------------------------
func shake_trees(origin: Vector3, radius: float, fx_ref = null, sound_ref = null) -> bool:
	if not visible or not fx_ref or tree_shake_cd > 0.0: return false
	if world.tree_spots.is_empty(): return false
	var r2 := radius * radius
	var hit_count := 0
	for t in world.tree_spots:
		var base_p: Vector3 = t.base
		var dx := base_p.x - origin.x
		var dz := base_p.z - origin.z
		if dx * dx + dz * dz < r2:
			fx_ref.foliage_shower(Vector3(t.pos), int(t.kind), 14)
			hit_count += 1
			if hit_count >= 2: break
	if hit_count > 0:
		tree_shake_cd = 0.24
		if sound_ref: sound_ref.play("wind", -18., rng.randf_range(1.15, 1.45))
		return true
	return false

# ----------------------------------------------------------------------
# Dynamic World Disturbance Hub: Gunfire, Cars, Horns, Dashes, Thunder!
# ----------------------------------------------------------------------
func disturb(origin: Vector3, radius: float, kind: String, fx_ref = null, sound_ref = null):
	if not visible: return
	# 1. Startle nearby ground bird flocks into explosive sky-burst flight!
	var scared_any := false
	for fl in flocks:
		if int(fl.state) != 0: continue
		var d: float = Vector3(fl.home).distance_to(origin)
		if d < radius:
			fl.state = 1
			fl.timer = rng.randf_range(12.5, 16.5)
			scared_any = true
			for m in fl.members:
				var away := (Vector3(m.pos) - origin)
				away.y = 0.0
				if away.length_squared() < 0.05: away = Vector3(rng.randf_range(-1., 1.), 0., rng.randf_range(-1., 1.))
				away = away.normalized().rotated(Vector3.UP, rng.randf_range(-0.65, 0.65))
				m.vel = away * rng.randf_range(10.0, 16.0) + Vector3.UP * rng.randf_range(7.2, 11.5)
			if fx_ref: fx_ref.feathers(fl.home, 8)
	if scared_any and sound_ref and bird_sound_cd <= 0.0:
		bird_sound_cd = 1.6
		sound_ref.play_3d("bird_scatter", origin, -7., rng.randf_range(0.92, 1.14), 140.0)

	# 2. Trigger dynamic citizen physical dodge/panic + overhead shout bubbles + spoken Mandarin voice!
	var reacted := false
	var spoken_line := ""
	var c_rad := radius * (0.72 if kind in ["gun", "blast"] else 0.85)
	for c in citizens:
		var cp := Vector3(c.pos.x, world.height(c.pos), c.pos.y)
		var d := cp.distance_to(origin)
		if d > c_rad: continue
		var away2 := Vector2(cp.x - origin.x, cp.z - origin.z)
		if away2.length_squared() < 0.04: away2 = Vector2.RIGHT
		c.flee_dir = away2.normalized()
		if kind in ["gun", "blast"]:
			c.state = 2
			c.react_timer = rng.randf_range(4.5, 6.8)
			c.bubble = REACT_GUN[rng.randi() % REACT_GUN.size()]
			c.bubble_col = Color("ff9282")
			c.bubble_time = 4.2
			reacted = true
		elif kind == "lamp":
			c.state = 1
			c.hop_y = 0.52
			c.react_timer = rng.randf_range(2.8, 4.0)
			c.bubble = REACT_LAMP[rng.randi() % REACT_LAMP.size()]
			c.bubble_col = Color("86f8ff")
			c.bubble_time = 4.2
			reacted = true
		elif kind == "horn":
			c.state = 1
			c.hop_y = 0.45
			c.react_timer = rng.randf_range(2.4, 3.6)
			c.bubble = REACT_HORN[rng.randi() % REACT_HORN.size()]
			c.bubble_col = Color("ffdc86")
			c.bubble_time = 3.8
			reacted = true
		elif kind == "car":
			if int(c.state) == 0:
				c.state = 1
				c.hop_y = 0.36
				c.react_timer = rng.randf_range(2.2, 3.4)
				c.bubble = REACT_CAR[rng.randi() % REACT_CAR.size()]
				c.bubble_col = Color("ffd87a")
				c.bubble_time = 3.6
				reacted = true
		elif kind == "hero" and int(c.state) == 0 and float(c.bubble_time) <= 0.0:
			c.bubble = REACT_HERO[rng.randi() % REACT_HERO.size()]
			c.bubble_col = Color("84ffeb")
			c.bubble_time = 3.8
			reacted = true
		if reacted and spoken_line.is_empty() and not String(c.bubble).is_empty():
			spoken_line = String(c.bubble)
	if reacted and sound_ref and chatter_sound_cd <= 0.0:
		chatter_sound_cd = 3.4
		if spoken_line.is_empty() or not sound_ref.speak_text(spoken_line, -5.5):
			sound_ref.play("chatter", -17., rng.randf_range(0.88, 1.18))

	if kind in ["gun", "blast"] and world.ecology and world.ecology.has_method("frighten_stags"):
		world.ecology.frighten_stags(origin, radius * 0.9)

	# 3. Blast nearby props & streetlamps flying on explosions / shockwaves, and shake trees!
	if kind in ["blast", "gun"]:
		var blast_r := 8.5 if kind == "blast" else 2.2
		for pr in props:
			var d := Vector3(pr.pos).distance_to(origin)
			if d < blast_r:
				var away := (Vector3(pr.pos) - origin)
				away.y = 0.0
				if away.length_squared() < 0.02: away = Vector3.FORWARD
				_launch_prop(pr, away.normalized() * (14.0 if kind == "blast" else 9.0) + Vector3.UP * (7.2 if kind == "blast" else 4.5), fx_ref, sound_ref)
		if kind == "blast":
			for lp in lamps:
				if lp.broken: continue
				var d := Vector3(lp.pos).distance_to(origin)
				if d < 10.5:
					var away := (Vector3(lp.pos) - origin)
					away.y = 0.0
					if away.length_squared() < 0.02: away = Vector3.FORWARD
					_smash_lamp(lp, away.normalized() * 14.5 + Vector3.UP * 6.5, fx_ref, sound_ref)
		shake_trees(origin, 11.5 if kind == "blast" else 7.2, fx_ref, sound_ref)

func hit_props_with_mover(mover_pos: Vector3, mover_vel: Vector3, radius: float, fx_ref = null, sound_ref = null):
	if not visible or mover_vel.length_squared() < 2.2: return
	var spd := clampf(mover_vel.length(), 4.5, 34.0)
	var m_dir := mover_vel.normalized()
	for pr in props:
		var pp: Vector3 = pr.pos
		if pp.distance_squared_to(mover_pos) > (radius + 0.85) * (radius + 0.85): continue
		if pr.knocked and Vector3(pr.vel).length_squared() > 25.0: continue
		var push_dir := (pp - mover_pos)
		push_dir.y = 0.0
		if push_dir.length_squared() < 0.01: push_dir = m_dir
		else: push_dir = push_dir.normalized()
		var launch := (push_dir * 0.55 + m_dir * 0.45).normalized() * (spd * 0.72 + 4.5) + Vector3.UP * clampf(spd * 0.28 + 2.8, 3.2, 10.5)
		_launch_prop(pr, launch, fx_ref, sound_ref)
	# Heavy vehicle impact snaps coastal streetlamps cleanly off their base with crackling sparks!
	if radius >= 1.5 and spd >= 7.0:
		for lp in lamps:
			if lp.broken: continue
			var lp_pos: Vector3 = lp.pos
			if lp_pos.distance_squared_to(mover_pos) > (radius + 1.05) * (radius + 1.05): continue
			var pdir := (lp_pos - mover_pos)
			pdir.y = 0.0
			if pdir.length_squared() < 0.01: pdir = m_dir
			else: pdir = pdir.normalized()
			var launch := (pdir * 0.45 + m_dir * 0.55).normalized() * (spd * 0.68 + 6.0) + Vector3.UP * clampf(spd * 0.26 + 4.2, 4.5, 11.5)
			_smash_lamp(lp, launch, fx_ref, sound_ref)

func _launch_prop(pr: Dictionary, velocity: Vector3, fx_ref = null, sound_ref = null):
	pr.knocked = true
	pr.settle_t = 0.0
	pr.vel = velocity
	pr.rvel = Vector3(rng.randf_range(-11., 11.), rng.randf_range(-9., 9.), rng.randf_range(-11., 11.))
	if fx_ref:
		var col := "ff8c42" if int(pr.kind) == 0 else ("d6a268" if int(pr.kind) == 1 else "6cf4ff")
		fx_ref.burst(Vector3(pr.pos) + Vector3.UP * 0.45, col, 8, 0.82)
	if sound_ref:
		sound_ref.play("hit", -14., rng.randf_range(0.82, 1.24))

func _smash_lamp(lp: Dictionary, velocity: Vector3, fx_ref = null, sound_ref = null):
	lp.broken = true
	lp.settle_t = 0.0
	lp.vel = velocity
	lp.rvel = Vector3(rng.randf_range(-5.5, 5.5), rng.randf_range(-3.2, 3.2), rng.randf_range(-5.5, 5.5))
	(lp.bulb as Node3D).visible = false
	(lp.halo as Node3D).visible = false
	var base_p: Vector3 = lp.pos
	if fx_ref:
		fx_ref.burst_dir(base_p + Vector3.UP * 0.6, Vector3.UP, "6cf8ff", 20, 1.45, 0.85)
		fx_ref.burst(base_p + Vector3.UP * 0.9, "ffe47a", 12, 1.1)
		fx_ref.pulse(base_p + Vector3.UP * 0.2, "6cf8ff", 4.8, Vector3.UP)
	if sound_ref:
		sound_ref.play("hit", -9., 0.72)
		sound_ref.play("buzz", -11., 1.28)
	disturb(base_p, 32.0, "lamp", fx_ref, sound_ref)

# ----------------------------------------------------------------------
# Citizen Direct E-Interaction & Solid Personal-Space Anti-Clipping!
# ----------------------------------------------------------------------
func nearest_citizen(pos: Vector3, max_dist := 4.8) -> int:
	if not visible: return -1
	var best := -1
	var best_d := max_dist
	for i in citizens.size():
		var c: Dictionary = citizens[i]
		var cn: Node3D = c.node
		if not is_instance_valid(cn) or not cn.visible: continue
		var d := pos.distance_to(cn.position)
		if d < best_d:
			best_d = d
			best = i
	return best

func talk_to_citizen(idx: int, player_pos: Vector3) -> Dictionary:
	if idx < 0 or idx >= citizens.size(): return {}
	var c: Dictionary = citizens[idx]
	var cn: Node3D = c.node
	var to_p := Vector2(player_pos.x - cn.position.x, player_pos.z - cn.position.z)
	if to_p.length_squared() > 0.04:
		cn.rotation.y = atan2(-to_p.x, -to_p.y)
	c.state = 1
	c.react_timer = 3.2
	c.hop_y = 0.42
	c.flee_dir = Vector2.ZERO
	var first_tip: bool = not bool(c.get("talked", false))
	c.talked = true
	var t_idx: int = int(c.get("tip_idx", 0))
	var line: String = CITIZEN_CHAT_TIPS[t_idx % CITIZEN_CHAT_TIPS.size()]
	c.tip_idx = (t_idx + 1) % CITIZEN_CHAT_TIPS.size()
	c.bubble = line
	c.bubble_col = Color("84ffeb")
	c.bubble_time = 5.4
	return {"name": String(c.name), "text": line, "pos": cn.position, "first_tip": first_tip}

func resolve_citizen_collision(xz: Vector2, alt: float, radius: float, is_car: bool) -> Vector2:
	if not visible: return xz
	var out := xz
	var min_d := (radius + 0.55) if not is_car else (radius + 0.95)
	for c in citizens:
		var cn: Node3D = c.node
		if not is_instance_valid(cn) or not cn.visible: continue
		if absf(alt - cn.position.y) > 2.2: continue
		var cp: Vector2 = c.pos
		var diff := out - cp
		var d := diff.length()
		if d < min_d:
			var nrm := diff / maxf(0.01, d)
			if is_car:
				# Citizen agilely dives/leaps clear of the vehicle bumper (zero body clipping!)
				var dodge_dir := -nrm
				var new_cp := out + dodge_dir * (min_d + 0.65)
				if not world.blocked(new_cp, world.height(new_cp) + 0.5, 0.35):
					c.pos = new_cp
					cn.position = Vector3(new_cp.x, world.height(new_cp) + 0.25, new_cp.y)
				c.state = 1
				c.hop_y = 0.52
				c.react_timer = 2.8
				c.flee_dir = dodge_dir
				if float(c.bubble_time) <= 0.4:
					c.bubble = REACT_CAR[rng.randi() % REACT_CAR.size()]
					c.bubble_col = Color("ffd87a")
					c.bubble_time = 3.6
			else:
				# Smooth personal-space shoulder slide on foot (zero hero-through-NPC clipping!)
				out = cp + nrm * min_d
	return out

# ----------------------------------------------------------------------
# Per-Frame Living World Simulation (Distance-culled for 60 FPS!)
# ----------------------------------------------------------------------
func _notification(what: int):
	if what == NOTIFICATION_VISIBILITY_CHANGED and not visible:
		for c in citizens:
			var ap: AnimationPlayer = c.ap
			if is_instance_valid(ap): ap.active = false

func tick(dt: float, eye: Vector3, player_speed: float, driving: bool, fx_ref = null, sound_ref = null):
	if not visible: return
	time += dt
	chatter_sound_cd = maxf(0.0, chatter_sound_cd - dt)
	bird_sound_cd = maxf(0.0, bird_sound_cd - dt)
	tree_shake_cd = maxf(0.0, tree_shake_cd - dt)
	var is_night: bool = world.light_level < 0.46

	# Continuous proximity disturbance from sprinting or fast-driving Ferrari!
	if driving and player_speed > 9.0:
		disturb(eye, clampf(14.0 + player_speed * 0.45, 16.0, 32.0), "car", fx_ref, sound_ref)
	elif not driving and player_speed > 8.5:
		disturb(eye, 13.5, "sprint", fx_ref, sound_ref)

	# 1. Tick High-Poly Articulated Seabird Flocks!
	for fl in flocks:
		var fhome: Vector3 = fl.home
		var dist_eye := fhome.distance_to(eye)
		var state: int = fl.state
		if state == 0 and dist_eye > 88.0: continue
		if state == 1:
			fl.timer = float(fl.timer) - dt
			if float(fl.timer) <= 0.0: fl.state = 2
		var all_back := true
		for m in fl.members:
			var n: Node3D = m.node
			n.visible = dist_eye < 92.0 or state != 0
			if not n.visible: continue
			var wl: Node3D = m.wl
			var wr: Node3D = m.wr
			var ph: float = m.phase
			if state == 0:
				var home: Vector3 = m.home
				m.peck_t = float(m.peck_t) - dt
				var hop := maxf(0.0, sin(time * 6.2 + ph)) * 0.09 if sin(time * 1.4 + ph) > 0.55 else 0.0
				var peck := 0.48 * maxf(0.0, sin(time * 9.5 + ph * 2.0)) if float(m.peck_t) < 0.35 else 0.0
				if float(m.peck_t) <= 0.0: m.peck_t = rng.randf_range(1.6, 4.2)
				n.position = home + Vector3(sin(time * 0.45 + ph) * 0.45, hop, cos(time * 0.38 + ph) * 0.45)
				n.rotation.x = peck
				if wl: wl.rotation = Vector3(0.12, 0.32, 0.72)
				if wr: wr.rotation = Vector3(0.12, -0.32, -0.72)
				m.pos = n.position
			elif state == 1:
				var pos: Vector3 = m.pos
				var vel: Vector3 = m.vel
				m.orbit_a = float(m.orbit_a) + dt * 1.35
				var target_p := fhome + Vector3(cos(float(m.orbit_a)) * float(m.orbit_r), float(m.orbit_h) + sin(time * 2.2 + ph) * 2.8, sin(float(m.orbit_a)) * float(m.orbit_r))
				var steer := (target_p - pos).normalized() * 14.5
				vel = vel.lerp(steer, minf(1.0, dt * 2.4))
				pos += vel * dt
				m.pos = pos
				m.vel = vel
				n.position = pos
				if Vector2(vel.x, vel.z).length_squared() > 0.1:
					n.rotation.y = lerp_angle(n.rotation.y, atan2(-vel.x, -vel.z), minf(1.0, dt * 8.0))
				n.rotation.x = clampf(vel.y * 0.06, -0.45, 0.45)
				var flap := sin(time * 22.0 + ph * 4.0) * 0.72
				if wl: wl.rotation = Vector3(0.0, 0.0, -flap)
				if wr: wr.rotation = Vector3(0.0, 0.0, flap)
			else:
				var home: Vector3 = m.home
				var pos: Vector3 = m.pos
				var to_h := home - pos
				var d := to_h.length()
				if d < 0.45:
					m.pos = home
					n.position = home
					n.rotation.x = 0.0
					if wl: wl.rotation = Vector3(0.12, 0.32, 0.72)
					if wr: wr.rotation = Vector3(0.12, -0.32, -0.72)
				else:
					all_back = false
					var dir := to_h / d
					pos += dir * minf(d, dt * 8.5)
					m.pos = pos
					n.position = pos
					n.rotation.y = lerp_angle(n.rotation.y, atan2(-dir.x, -dir.z), minf(1.0, dt * 6.0))
					var flap := sin(time * 14.0 + ph) * 0.42
					if wl: wl.rotation = Vector3(0.0, 0.0, -flap)
					if wr: wr.rotation = Vector3(0.0, 0.0, flap)
		if state == 2 and all_back:
			fl.state = 0

	# 2. Tick High-Poly Skeletal Strolling Citizens (Smart 8-Rig Active Skinning Budget + 118m Visible Crowd!)
	var active_rigs := 0
	for c in citizens:
		var node: Node3D = c.node
		var p2: Vector2 = c.pos
		var py: float = world.height(p2)
		var pos3 := Vector3(p2.x, py, p2.y)
		var dist := pos3.distance_to(eye)
		var ap: AnimationPlayer = c.ap
		node.visible = dist < 165.0
		var want_anim := node.visible and dist < 52.0 and active_rigs < 8
		if want_anim: active_rigs += 1
		if ap:
			ap.active = want_anim
		if not node.visible: continue
		if float(c.bubble_time) > 0.0:
			c.bubble_time = maxf(0.0, float(c.bubble_time) - dt)
			if float(c.bubble_time) <= 0.0: c.bubble = ""
		var state: int = c.state
		var move_v := Vector2.ZERO
		if float(c.hop_y) > 0.0:
			c.hop_y = maxf(0.0, float(c.hop_y) - dt * 2.2)
		if state == 1:
			c.react_timer = float(c.react_timer) - dt
			if float(c.react_timer) > 1.7:
				move_v = Vector2(c.flee_dir) * 2.8
			if float(c.react_timer) <= 0.0: c.state = 0
		elif state == 2:
			c.react_timer = float(c.react_timer) - dt
			move_v = Vector2(c.flee_dir) * 5.0
			if p2.distance_to(Vector2(c.home)) > 26.0: move_v = Vector2.ZERO
			if float(c.react_timer) <= 0.0: c.state = 0
		else:
			var home2: Vector2 = c.home
			var pdir: Vector2 = c.dir
			var proj := (p2 - home2).dot(pdir)
			if absf(proj) > float(c.patrol):
				pdir = -pdir
				c.dir = pdir
			move_v = pdir * float(c.speed)
			c.chat_cd = float(c.chat_cd) - dt
			if dist < 42.0 and float(c.chat_cd) <= 0.0 and float(c.bubble_time) <= 0.0:
				c.chat_cd = rng.randf_range(8.0, 14.0)
				c.bubble = _pick_ambient_line(is_night)
				c.bubble_col = Color("fff7dc") if not is_night else Color("8ff8ff")
				c.bubble_time = 4.8
		if move_v.length_squared() > 0.04:
			var cand := p2 + move_v * dt
			var ch: float = world.height(cand)
			var prop_hit := false
			if world.story:
				var pres: Dictionary = world.story.resolve_prop_collision(cand, ch, 0.45)
				prop_hit = bool(pres.hit)
			if ch > world.SEA + 0.6 and not world.blocked(cand, ch + 0.5, 0.35) and not prop_hit:
				p2 = cand
				py = ch
				c.pos = p2
			else:
				c.dir = -Vector2(c.dir)
			var target_yaw := atan2(-move_v.x, -move_v.y)
			node.rotation.y = lerp_angle(node.rotation.y, target_yaw, minf(1.0, dt * 8.0))
		elif dist < 14.0:
			var to_e := Vector2(eye.x - p2.x, eye.z - p2.y)
			if to_e.length_squared() > 0.25:
				node.rotation.y = lerp_angle(node.rotation.y, atan2(-to_e.x, -to_e.y), minf(1.0, dt * 5.0))
		var hop_off := sin(clampf(float(c.hop_y) * 2.0, 0.0, 1.0) * PI) * 0.42
		node.position = Vector3(p2.x, py + hop_off, p2.y)
		# Drive authentic skeletal mocap Idle / Walk / Run clip!
		if ap and ap.active:
			var clips: Dictionary = c.clips
			var want := "run" if (state == 2 and move_v.length_squared() > 0.5) else ("walk" if move_v.length_squared() > 0.05 else "idle")
			var clip_name: String = String(clips.get(want, ""))
			if not clip_name.is_empty() and String(c.cur_clip) != want:
				c.cur_clip = want
				ap.play(clip_name, 0.22)
			ap.speed_scale = 1.32 if want == "run" else (1.05 if want == "walk" else 0.92)

	# 3. Tick Knocked Roadside Props
	for pr in props:
		if not pr.knocked: continue
		var pos: Vector3 = pr.pos
		var vel: Vector3 = pr.vel
		var rot: Vector3 = pr.rot
		var rvel: Vector3 = pr.rvel
		var n: Node3D = pr.node
		if vel.length_squared() > 0.04 or pos.y > world.height(Vector2(pos.x, pos.z)) + 0.06:
			vel.y -= 21.0 * dt
			pos += vel * dt
			rot += rvel * dt
			var fy: float = world.height(Vector2(pos.x, pos.z))
			if pos.y <= fy + 0.04:
				pos.y = fy + 0.04
				if absf(vel.y) > 1.4:
					vel.y = absf(vel.y) * 0.36
					vel.x *= 0.65
					vel.z *= 0.65
					rvel *= 0.62
				else:
					vel = Vector3.ZERO
					rvel = Vector3.ZERO
			pr.pos = pos; pr.vel = vel; pr.rot = rot; pr.rvel = rvel
			n.position = pos; n.rotation = rot
		else:
			pr.settle_t = float(pr.settle_t) + dt
			if float(pr.settle_t) > 18.0 and Vector3(pr.home).distance_to(eye) > 65.0:
				pr.knocked = false
				pr.pos = pr.home; pr.rot = Vector3.ZERO
				n.position = pr.home; n.rotation = Vector3.ZERO

	# 4. Tick Smashable Coastal Streetlamps + Dynamic Dusk/Night Lantern Glow!
	for lp in lamps:
		var n: Node3D = lp.node
		if not lp.broken:
			var lit := is_night and Vector3(lp.home).distance_squared_to(eye) < 260.0 * 260.0
			(lp.bulb as Node3D).visible = lit
			(lp.halo as Node3D).visible = lit
			continue
		var pos: Vector3 = lp.pos
		var vel: Vector3 = lp.vel
		var rot: Vector3 = lp.rot
		var rvel: Vector3 = lp.rvel
		if vel.length_squared() > 0.08 or pos.y > world.height(Vector2(pos.x, pos.z)) + 0.25:
			vel.y -= 20.5 * dt
			pos += vel * dt
			rot += rvel * dt
			var fy: float = world.height(Vector2(pos.x, pos.z))
			if pos.y <= fy + 0.22:
				pos.y = fy + 0.22
				if absf(vel.y) > 1.8:
					vel.y = absf(vel.y) * 0.32
					vel.x *= 0.60
					vel.z *= 0.60
					rvel *= 0.58
					if fx_ref: fx_ref.burst(pos, "6cf8ff", 6, 0.7)
				else:
					vel = Vector3.ZERO
					rvel = Vector3.ZERO
					rot.z = PI * 0.48
			lp.pos = pos; lp.vel = vel; lp.rot = rot; lp.rvel = rvel
			n.position = pos; n.rotation = rot
		else:
			lp.settle_t = float(lp.settle_t) + dt
			if float(lp.settle_t) > 25.0 and Vector3(lp.home).distance_to(eye) > 110.0:
				lp.broken = false
				lp.pos = lp.home
				lp.rot = Vector3(0., float(lp.home_yaw), 0.)
				n.position = lp.home
				n.rotation = lp.rot

	# 5. Tick 4-Car Midnight Neon Drift Crew (Cruises Coastal Highway at Dusk/Night!)
	var total_len: float = world.track.get_baked_length()
	for mc in neon_crew:
		var cn: Node3D = mc.node
		cn.visible = is_night
		if not is_night: continue
		mc.dist = fposmod(float(mc.dist) + float(mc.spd) * dt, total_len)
		var p0: Vector2 = world.track.sample_baked(float(mc.dist))
		var p1: Vector2 = world.track.sample_baked(fposmod(float(mc.dist) + 5.0, total_len))
		var fwd2 := (p1 - p0).normalized()
		var right2 := Vector2(fwd2.y, -fwd2.x)
		var pos2 := p0 + right2 * float(mc.lane)
		var gh := maxf(world.height(pos2), world.deck_height(pos2, 260.))
		var pos3 := Vector3(pos2.x, gh + 0.06, pos2.y)
		cn.position = pos3
		cn.rotation.y = atan2(-fwd2.x, -fwd2.y)
		if fx_ref and pos3.distance_squared_to(eye) < 120.0 * 120.0 and rng.randf() < dt * 8.0:
			fx_ref.burst(pos3 + Vector3(-fwd2.x * 1.9, 0.25, -fwd2.y * 1.9), String(mc.neon), 2, 0.45)

func _pick_ambient_line(is_night := false) -> String:
	if is_night and rng.randf() < 0.65:
		return IDLE_LINES_NIGHT[rng.randi() % IDLE_LINES_NIGHT.size()]
	if world.map_id == world.MapId.DESERT and rng.randf() < 0.55:
		return IDLE_LINES_DESERT[rng.randi() % IDLE_LINES_DESERT.size()]
	if world.map_id == world.MapId.FROST and rng.randf() < 0.55:
		return IDLE_LINES_FROST[rng.randi() % IDLE_LINES_FROST.size()]
	if IDLE_LINES_WEATHER.has(world.weather) and rng.randf() < 0.55:
		var wl: Array = IDLE_LINES_WEATHER[world.weather]
		return String(wl[rng.randi() % wl.size()])
	return IDLE_LINES_GENERAL[rng.randi() % IDLE_LINES_GENERAL.size()]
