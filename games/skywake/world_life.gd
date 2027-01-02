extends Node3D

const Art = preload("res://platform/render/art.gd")
const WorldLifeBuilder = preload("res://games/skywake/world_life_builder.gd")
const WorldLifeReactions = preload("res://games/skywake/world_life_reactions.gd")
const SEABIRD_SCENE = preload("res://assets/wildlife/seabird_pro.glb")
const CITIZEN_SCENES = [
	preload("res://assets/chars/lingfeng_pro.glb"),
	preload("res://assets/chars/muyu_pro.glb"),
]
const LAMP_SCENE = preload("res://assets/scifi/streetlamp_pro.glb")
const CAR_SCENE = preload("res://assets/vehicles/supercar.glb")
const ROAD_CONE_SCENE = preload("res://assets/props/road_cone_pro.glb")
const CEDAR_CASK_SCENE = preload("res://assets/props/cedar_cask_pro.glb")
const HARBOR_DRUM_SCENE = preload("res://assets/props/harbor_drum_pro.glb")
const UMBRELLA_SCENE = preload("res://assets/props/rain_umbrella_pro.glb")
static var _umbrella_mats := {}
static var _bird_meshes := {}
const ANIME_SHADER = preload("res://shaders/anime_char.gdshader")
const UMBRELLA_COLORS = ["e84c52", "38a8e8", "f4be44", "5ad4b8", "a86ce8", "eef4fa"]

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
var _prox_disturb_cd := 0.0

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
	2: ["幸好带了伞，镜海这场暴雨说下就下！", "哇要打雷下大雨了，快撑伞找屋檐躲雨！", "雨天霓虹倒映在湿漉漉的路面上真好看～"],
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
const REACT_AIM = [
	"别开枪！！我举手！！",
	"行者冷静！别拿枪对着我啊！",
	"大哥有话好好说，先把枪放下！",
	"救命！我是普通市民！别瞄着我！",
]
const REACT_GLIDE = [
	"快看天上！滑翔翼掠过头顶了！",
	"哇——行者从空中飞过去了好帅！",
	"迎着海风飞翔的感觉一定超自由吧！",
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
	if world.map_id == world.MapId.PACIFIC:
		_build_smashable_lamps()
		_build_neon_crew()
	# Tight distance culling on human-scale LivingWorld NPCs/birds/props/lamps (slashes off-horizon draw calls!)
	var is_gles3 := RenderingServer.get_current_rendering_method() == "gl_compatibility"
	var life_vis := 42.0 if is_gles3 else 155.0
	for mi_n in find_children("*", "MeshInstance3D", true, false):
		var mi := mi_n as MeshInstance3D
		if not mi: continue
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if is_gles3 and "face" in mi.name.to_lower():
			mi.visibility_range_end = 18.0
		elif mi.visibility_range_end <= 0.0 or mi.visibility_range_end > life_vis + 20.0:
			mi.visibility_range_end = life_vis

# ----------------------------------------------------------------------
# 1. High-Poly Sculpted Ground Bird Flocks (seabird_pro.glb + WingL/WingR!)
# ----------------------------------------------------------------------
func _build_bird_flocks():
	WorldLifeBuilder.build_bird_flocks(self)

func _near_wind_tower(p: Vector2, pad: float) -> bool:
	for s: Vector2 in world.SITES:
		if p.distance_to(s) < pad:
			return true
	return false

func _find_clear_citizen_spot(want: Vector2) -> Vector2:
	# Guarantee citizens spawn on open, flat, walkable plazas/sidewalks (clear of walls, cliff ditches, AND Wind Tower pedestals!)
	var rings: Array[float] = [0.0, 4.0, 8.0, 13.0, 18.0, 24.0, 30.0, 36.0]
	for rad: float in rings:
		var steps := 1 if rad <= 0.1 else 16
		for si in steps:
			var ang := float(si) * TAU / float(steps)
			var cand: Vector2 = want + Vector2(cos(ang), sin(ang)) * rad
			var gh: float = world.height(cand)
			if gh < world.SEA + 1.0: continue
			if _near_wind_tower(cand, 27.0): continue
			if world.slope(cand).y < 0.89: continue
			if world.road_distance(cand) < 6.4: continue
			if world.blocked(cand, gh + 0.4, 1.55): continue
			if world.story and bool(world.story.resolve_prop_collision(cand, gh + 0.2, 1.35).hit): continue
			return cand
	return want

func _build_citizens():
	WorldLifeBuilder.build_citizens(self)

func _build_knockable_props():
	WorldLifeBuilder.build_knockable_props(self)

func _build_smashable_lamps():
	WorldLifeBuilder.build_smashable_lamps(self)

func _build_neon_crew():
	WorldLifeBuilder.build_neon_crew(self)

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

	if kind == "strike":
		return
	# 2. Trigger dynamic citizen physical dodge/panic + overhead shout bubbles + spoken Mandarin voice!
	var reacted := false
	var spoken_line := ""
	var c_rad := radius * (0.72 if kind in ["gun", "blast"] else 0.85)
	var c_rad_sq := c_rad * c_rad
	for c in citizens:
		if int(c.state) == 5: continue
		var dx_c := float(c.pos.x) - origin.x
		var dz_c := float(c.pos.y) - origin.z
		if dx_c * dx_c + dz_c * dz_c > c_rad_sq: continue
		var cp := Vector3(c.pos.x, world.height(c.pos), c.pos.y)
		var d := cp.distance_to(origin)
		if d > c_rad: continue
		# Crosswalk pedestrians safely waiting on the curb calmly yield to passing cars instead of panicking off the sidewalk!
		if kind == "car" and bool(c.get("crosswalk", false)) and d > 6.0:
			var cw_off := absf((Vector2(c.pos) - Vector2(c.cross_center)).dot(Vector2(c.cross_axis).normalized()))
			if cw_off >= 8.6:
				continue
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
	if reacted and chatter_sound_cd <= 0.0:
		chatter_sound_cd = 3.4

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
			# Launch smashed streetlamps outward away from the lane center so poles clear the road cleanly!
			var side_away := pdir - m_dir * clampf(pdir.dot(m_dir), -0.35, 0.65)
			if side_away.length_squared() > 0.02: side_away = side_away.normalized()
			else: side_away = Vector3(-m_dir.z, 0.0, m_dir.x)
			var launch := (side_away * 0.72 + m_dir * 0.28).normalized() * (spd * 0.58 + 7.5) + Vector3.UP * clampf(spd * 0.22 + 3.6, 4.0, 9.0)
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
const REACT_HIT = ["哎哟！你干什么？！", "别打了！我是镜海居民！", "住手！风行者怎么动手了？！", "疼死了！快躲开！"]
const REACT_DOWN = ["哎哟喂！被掀翻了！！", "咳咳…快爬起来跑！！", "救命啊！！治安队快来！！"]
const REACT_WITNESS = ["天啊！那边出事了！", "别打了！快退后！", "怎么突然动起手来了？！"]
const REACT_BUMP = ["借过也不喊一声！", "哇，好快的身法！", "小心点，撞着啦！"]
var last_car_knockdown := Vector3.INF
const PAIR_CHATS = [
	["听说昨晚镜海塔顶又亮了？", "对啊，海风都带着电离子味！"],
	["风铃咖啡新出的海盐拿铁超赞！", "待会儿一起去买一杯？"],
	["刚刚那辆超跑开得好快！", "镜海高速车手越来越猛了～"],
	["今天天气真舒服，云层像画一样。", "适合去海边看风翼滑翔！"],
]

func knockdown_citizen(c: Dictionary, push_dir: Vector2, fx_ref = null, sound_ref = null):
	WorldLifeReactions.knockdown_citizen(self, c, push_dir, fx_ref, sound_ref)

func knockdown_in_radius(at: Vector3, radius: float, fx_ref = null, sound_ref = null) -> int:
	return WorldLifeReactions.knockdown_in_radius(self, at, radius, fx_ref, sound_ref)

func _apply_citizen_strike(c: Dictionary, push_dir: Vector2, power: float, hit_pos: Vector3, fx_ref, sound_ref):
	WorldLifeReactions.apply_citizen_strike(self, c, push_dir, power, hit_pos, fx_ref, sound_ref)

func hit_citizens_melee(origin: Vector3, dir2: Vector2, reach: float, power: float, fx_ref = null, sound_ref = null) -> Dictionary:
	return WorldLifeReactions.hit_citizens_melee(self, origin, dir2, reach, power, fx_ref, sound_ref)

func hit_citizens_ray(origin: Vector3, dir: Vector3, max_dist: float, power: float, fx_ref = null, sound_ref = null) -> Dictionary:
	return WorldLifeReactions.hit_citizens_ray(self, origin, dir, max_dist, power, fx_ref, sound_ref)

func hit_citizens_point(point: Vector3, radius: float, push3: Vector3, power: float, fx_ref = null, sound_ref = null) -> bool:
	return WorldLifeReactions.hit_citizens_point(self, point, radius, push3, power, fx_ref, sound_ref)

func hit_citizens_segment(seg_a: Vector3, seg_b: Vector3, radius: float, push3: Vector3, power: float, fx_ref = null, sound_ref = null) -> bool:
	return WorldLifeReactions.hit_citizens_segment(self, seg_a, seg_b, radius, push3, power, fx_ref, sound_ref)

func nearest_citizen(pos: Vector3, max_dist := 4.8) -> int:
	return WorldLifeReactions.nearest_citizen(self, pos, max_dist)

func calm_nearby_citizens(origin: Vector3, radius := 24.0):
	WorldLifeReactions.calm_nearby_citizens(self, origin, radius)

func react_to_aim(cam_pos: Vector3, cam_dir: Vector3, max_dist := 14.0, sound_ref = null, los_fn: Callable = Callable()) -> int:
	return WorldLifeReactions.react_to_aim(self, cam_pos, cam_dir, max_dist, sound_ref, los_fn)

func talk_to_citizen(idx: int, player_pos: Vector3) -> Dictionary:
	return WorldLifeReactions.talk_to_citizen(self, idx, player_pos)

func resolve_citizen_collision(xz: Vector2, alt: float, radius: float, is_car: bool, mover_speed := 0.0, fx_ref = null, sound_ref = null) -> Vector2:
	return WorldLifeReactions.resolve_citizen_collision(self, xz, alt, radius, is_car, mover_speed, fx_ref, sound_ref)

# ----------------------------------------------------------------------
# Per-Frame Living World Simulation (Distance-culled for 60 FPS!)
# ----------------------------------------------------------------------
func _notification(what: int):
	if what == NOTIFICATION_VISIBILITY_CHANGED and not visible:
		for c in citizens:
			var ap: AnimationPlayer = c.ap
			if is_instance_valid(ap): ap.active = false

static func clear_caches():
	_umbrella_mats.clear()
	_bird_meshes.clear()

func _exit_tree():
	_cit_mat_cache.clear()
	_crew_meshes.clear()

func tick(dt: float, eye: Vector3, player_speed: float, driving: bool, fx_ref = null, sound_ref = null, gliding := false):
	if not visible: return
	time += dt
	chatter_sound_cd = maxf(0.0, chatter_sound_cd - dt)
	bird_sound_cd = maxf(0.0, bird_sound_cd - dt)
	tree_shake_cd = maxf(0.0, tree_shake_cd - dt)
	_prox_disturb_cd = maxf(0.0, _prox_disturb_cd - dt)
	var is_night: bool = world.light_level < 0.46
	var is_late_night: bool = world.hour < 5.5
	var is_storm: bool = world.is_raining() if world.has_method("is_raining") else (world.weather == world.Weather.STORM and world.map_id == world.MapId.PACIFIC)

	# Continuous proximity disturbance from sprinting or fast-driving Ferrari (throttled to 4 Hz)!
	if _prox_disturb_cd <= 0.0:
		if driving and player_speed > 9.0:
			_prox_disturb_cd = 0.25
			disturb(eye, clampf(14.0 + player_speed * 0.45, 16.0, 32.0), "car", fx_ref, sound_ref)
		elif not driving and player_speed > 8.5:
			_prox_disturb_cd = 0.25
			disturb(eye, 13.5, "sprint", fx_ref, sound_ref)

	# 1. Tick High-Poly Articulated Seabird Flocks!
	for fl in flocks:
		var fhome: Vector3 = fl.home
		var dist_eye := fhome.distance_to(eye)
		var state: int = fl.state
		if state == 0 and dist_eye > 88.0:
			if not bool(fl.get("culled", false)):
				fl["culled"] = true
				for m in fl.members:
					(m.node as Node3D).visible = false
			continue
		fl["culled"] = false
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
				# Negative X pitches -Z seabird beak DOWNWARD toward ground; wings folded cleanly along flanks!
				n.rotation.x = -peck
				if wl: wl.rotation = Vector3(-0.08, 1.28, -0.14)
				if wr: wr.rotation = Vector3(-0.08, -1.28, 0.14)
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
					if wl: wl.rotation = Vector3(-0.08, 1.28, -0.14)
					if wr: wr.rotation = Vector3(-0.08, -1.28, 0.14)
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

	# 2. Tick High-Poly Skeletal Living Citizens (Distance-Sorted 14-Rig Budget + Pair Conversations!)
	var eye2 := Vector2(eye.x, eye.z)
	var near_order: Array = []
	for ci in citizens.size():
		var c0: Dictionary = citizens[ci]
		var d2_sq := Vector2(c0.pos).distance_squared_to(eye2)
		if d2_sq > 118.0 * 118.0:
			(c0.node as Node3D).visible = false
			var ap0: AnimationPlayer = c0.ap
			if ap0: ap0.active = false
		else:
			near_order.append([d2_sq, ci])
	near_order.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
	var active_rigs := 0
	for entry in near_order:
		var ci: int = int(entry[1])
		var c: Dictionary = citizens[ci]
		var node: Node3D = c.node
		var inst: Node3D = c.inst
		var p2: Vector2 = c.pos
		var ap: AnimationPlayer = c.ap
		var py: float = world.height(p2)
		var pos3 := Vector3(p2.x, py, p2.y)
		var dist := pos3.distance_to(eye)
		var skel: Skeleton3D = c.skel
		node.visible = dist < 108.0
		var is_cw: bool = bool(c.get("crosswalk", false))
		var want_anim := node.visible and dist < 62.0 and (active_rigs < 14 or is_cw)
		if want_anim: active_rigs += 1
		if ap:
			ap.active = want_anim
		if not node.visible: continue
		if float(c.bubble_time) > 0.0:
			c.bubble_time = maxf(0.0, float(c.bubble_time) - dt)
			if float(c.bubble_time) <= 0.0: c.bubble = ""
		c.wary_t = maxf(0.0, float(c.wary_t) - dt)
		c.greet_t = maxf(0.0, float(c.greet_t) - dt)
		c.greet_cd = maxf(0.0, float(c.greet_cd) - dt)
		c.pair_cd = maxf(0.0, float(c.pair_cd) - dt)
		c.hit_stagger = maxf(0.0, float(c.hit_stagger) - dt)
		var hv: Vector2 = c.hit_vel
		c.hit_vel = hv.move_toward(Vector2.ZERO, dt * 16.5)
		var state: int = int(c.state)
		var move_v := Vector2.ZERO
		if float(c.hop_y) > 0.0:
			c.hop_y = maxf(0.0, float(c.hop_y) - dt * 2.4)
		if state == 5:
			# Physical Knockdown -> Ground Sprawl -> Push-Up Recovery -> Panic Flee!
			if float(c.hit_stagger) > 0.0:
				move_v = hv
			if float(c.down_t) > 0.0:
				c.down_t = maxf(0.0, float(c.down_t) - dt)
			elif float(c.recover_t) > 0.0:
				c.recover_t = maxf(0.0, float(c.recover_t) - dt)
			else:
				c.state = 2
				c.react_timer = rng.randf_range(4.2, 6.2)
		elif float(c.hit_stagger) > 0.0:
			move_v = hv
		elif state == 1:
			c.react_timer = float(c.react_timer) - dt
			if float(c.react_timer) > 1.7:
				move_v = Vector2(c.flee_dir) * 2.8
			if float(c.react_timer) <= 0.0: c.state = 0
		elif state == 2:
			c.react_timer = float(c.react_timer) - dt
			var fdir: Vector2 = Vector2(c.flee_dir)
			if p2.distance_to(Vector2(c.home)) > 36.0:
				# Curve smoothly around the neighborhood block instead of freezing mid-sprint!
				var to_home := (Vector2(c.home) - p2).normalized()
				var tangent := Vector2(-to_home.y, to_home.x)
				fdir = (fdir + (to_home * 0.45 + tangent * 0.55) * dt * 2.8).normalized()
				c.flee_dir = fdir
			move_v = fdir * 5.0
			if float(c.react_timer) <= 0.0: c.state = 0
		elif state == 4:
			# Gun-Aim Surrender: citizen freezes with both hands raised high, faces player & backs off slightly if crowded!
			c.react_timer = float(c.react_timer) - dt
			var to_p4 := Vector2(eye.x - p2.x, eye.z - p2.y)
			if to_p4.length_squared() > 0.09:
				node.rotation.y = lerp_angle(node.rotation.y, atan2(-to_p4.x, -to_p4.y), minf(1.0, dt * 10.0))
				if to_p4.length() < 2.6:
					move_v = -to_p4.normalized() * 0.9
			if float(c.react_timer) <= 0.0:
				c.state = 0
		elif state == 3:
			# Living Pair Conversation: two citizens stand face-to-face chatting & gesturing!
			c.react_timer = float(c.react_timer) - dt
			var pidx: int = int(c.pair_idx)
			if pidx >= 0 and pidx < citizens.size():
				var partner: Dictionary = citizens[pidx]
				var to_pt := Vector2(partner.pos) - p2
				if to_pt.length_squared() > 0.16:
					node.rotation.y = lerp_angle(node.rotation.y, atan2(-to_pt.x, -to_pt.y), minf(1.0, dt * 6.0))
			if float(c.react_timer) <= 0.0:
				c.state = 0
				c.pair_idx = -1
				c.pair_cd = rng.randf_range(12.0, 22.0)
		else:
			# Mirror City Zebra-Crosswalk Pedestrians: obey traffic signals, walk cleanly across painted stripes & yield politely at the curb to oncoming vehicles!
			if bool(c.get("crosswalk", false)):
				var cc: Vector2 = c.cross_center
				var axis: Vector2 = Vector2(c.cross_axis).normalized()
				var off_along := (p2 - cc).dot(axis)
				var on_curb := absf(off_along) >= 8.6
				var car_near := driving and dist < 18.5 and player_speed > 3.8
				if not car_near and world and not world.traffic.is_empty():
					for tc in world.traffic:
						var tnd: Node3D = tc.get("node", null)
						if is_instance_valid(tnd) and tnd.visible and float(tc.get("speed", 0.0)) > 2.0:
							if Vector2(tnd.position.x, tnd.position.z).distance_to(p2) < 16.0:
								car_near = true
								break
				var walk_signal: bool = world.is_red_for_axis(0)
				if on_curb and (car_near or not walk_signal):
					move_v = Vector2.ZERO
					if car_near and float(c.bubble_time) <= 0.15:
						c.bubble = "先让车过！"
						c.bubble_col = Color("ffe088")
						c.bubble_time = 2.4
				else:
					var pdir: Vector2 = c.dir
					if (p2 - cc).dot(pdir) > float(c.patrol):
						pdir = -pdir
						c.dir = pdir
						c.pause_t = 1.6
					if float(c.pause_t) > 0.0:
						c.pause_t = maxf(0.0, float(c.pause_t) - dt)
						move_v = Vector2.ZERO
					else:
						# Gently hold crosswalk centerline while crossing; jog briskly if mid-street when a car approaches!
						var lateral := (cc - p2) - axis * (cc - p2).dot(axis)
						var brisk := 1.85 if (car_near and not on_curb) else (1.55 if is_storm else 1.15)
						move_v = (pdir + lateral * 0.45).normalized() * float(c.speed) * brisk if want_anim else Vector2.ZERO
			# Organic Stroll <-> Pause-and-Look <-> Pair-Chat cycle!
			elif float(c.pause_t) > 0.0:
				c.pause_t = maxf(0.0, float(c.pause_t) - dt)
				if float(c.pause_t) <= 0.0:
					c.stroll_t = rng.randf_range(5.5, 11.5)
					c.dir = Vector2(c.dir).rotated(rng.randf_range(-0.9, 0.9)).normalized()
			else:
				c.stroll_t = maxf(0.0, float(c.stroll_t) - dt)
				if float(c.stroll_t) <= 0.0:
					c.pause_t = rng.randf_range(2.6, 5.2)
				else:
					var home2: Vector2 = c.home
					var pdir: Vector2 = c.dir
					var proj := (p2 - home2).dot(pdir)
					if proj > float(c.patrol):
						pdir = -pdir
						c.dir = pdir
					move_v = pdir * float(c.speed) * (1.62 if is_storm else 1.0) if want_anim else Vector2.ZERO
			# Opportunistically pair up with another calm citizen nearby for a living conversation (quiet during 00:00..05:30 late-night!)
			var pair_ready: bool = not is_cw and not is_late_night and float(c.pair_cd) <= (2.5 if is_night else 0.0) and not is_storm
			if want_anim and pair_ready and float(c.wary_t) <= 0.0 and dist < 48.0 and (Engine.get_physics_frames() % 12 == ci % 12):
				for oj in range(ci + 1, citizens.size()):
					var other: Dictionary = citizens[oj]
					if int(other.state) != 0 or float(other.pair_cd) > 0.0 or float(other.wary_t) > 0.0: continue
					if p2.distance_to(Vector2(other.pos)) < 3.4:
						var chat_dur := rng.randf_range(4.5, 7.0)
						var dlg: Array = PAIR_CHATS[rng.randi() % PAIR_CHATS.size()]
						c.state = 3; c.pair_idx = oj; c.react_timer = chat_dur; c.greet_t = 1.2
						other.state = 3; other.pair_idx = ci; other.react_timer = chat_dur; other.greet_t = 1.2
						if dist < 26.0 and float(c.bubble_time) <= 0.0:
							c.bubble = String(dlg[0]); c.bubble_col = Color("fff7dc"); c.bubble_time = 3.2
							other.bubble = String(dlg[1]); other.bubble_col = Color("a4f8ff"); other.bubble_time = 4.6
							if sound_ref and chatter_sound_cd <= 0.0 and dist < 22.0:
								chatter_sound_cd = 5.5
								sound_ref.play_3d("chatter", pos3 + Vector3.UP * 1.5, -14.5, rng.randf_range(0.88, 1.14), 28.0)
						move_v = Vector2.ZERO
						break
			# Glider-overhead awe reaction: citizens look up and cheer when player swoops overhead!
			if gliding and float(c.greet_cd) <= 0.0 and float(c.wary_t) <= 0.0:
				var h_dist := Vector2(eye.x - p2.x, eye.z - p2.y).length()
				var alt_diff := eye.y - py
				if h_dist < 16.0 and alt_diff > 3.2 and alt_diff < 22.0:
					c.greet_t = 1.65
					c.greet_cd = 12.0
					c.pause_t = maxf(float(c.pause_t), 2.2)
					move_v = Vector2.ZERO
					if float(c.bubble_time) <= 0.25:
						c.bubble = REACT_GLIDE[rng.randi() % REACT_GLIDE.size()]
						c.bubble_col = Color("76f7ff")
						c.bubble_time = 3.6
			# Warm player proximity greeting wave when passing calmly!
			if not driving and dist < 5.0 and player_speed < 4.5 and float(c.greet_cd) <= 0.0 and float(c.wary_t) <= 0.0:
				c.greet_t = 1.45
				c.greet_cd = 14.0
				c.pause_t = maxf(float(c.pause_t), 2.0)
				move_v = Vector2.ZERO
				if float(c.bubble_time) <= 0.0:
					c.bubble = REACT_HERO[rng.randi() % REACT_HERO.size()]
					c.bubble_col = Color("84ffeb")
					c.bubble_time = 3.2
			c.chat_cd = float(c.chat_cd) - dt
			if not is_late_night and dist < 38.0 and float(c.chat_cd) <= 0.0 and float(c.bubble_time) <= 0.0:
				c.chat_cd = rng.randf_range(9.0, 15.0)
				c.bubble = _pick_ambient_line(is_night)
				c.bubble_col = Color("fff7dc") if not is_night else Color("8ff8ff")
				c.bubble_time = 4.4
		if move_v.length_squared() > 0.04:
			var cand := p2 + move_v * dt
			var ch: float = world.height(cand)
			var prop_hit := false
			if dist < 55.0 and world.story:
				var pres: Dictionary = world.story.resolve_prop_collision(cand, ch, 0.45)
				prop_hit = bool(pres.hit)
			if not prop_hit and world.has_meta("interiors_ref"):
				var ir_c = world.get_meta("interiors_ref")
				if ir_c and ir_c.visible and (ir_c.slide_player(cand, ch + 0.4, 0.45).distance_squared_to(cand) > 0.001 or ir_c.is_inside_any(Vector3(cand.x, ch + 0.5, cand.y))):
					prop_hit = true
			if not prop_hit and world.has_meta("chemistry_ref"):
				var ch_c = world.get_meta("chemistry_ref")
				if ch_c and ch_c.visible:
					for fp_d in ch_c.fires:
						if Vector2(Vector3(fp_d.pos).x, Vector3(fp_d.pos).z).distance_to(cand) < 3.4:
							prop_hit = true
							break
			var tower_clear := is_cw or not _near_wind_tower(cand, 22.0)
			if ch > world.SEA + 0.6 and world.slope(cand).y >= 0.86 and tower_clear and not world.blocked(cand, ch + 0.5, 0.45) and not prop_hit:
				p2 = cand
				py = ch
				c.pos = p2
			else:
				c.dir = -Vector2(c.dir)
				c.hit_vel = Vector2.ZERO
			if float(c.hit_stagger) <= 0.0:
				var target_yaw := atan2(-move_v.x, -move_v.y)
				node.rotation.y = lerp_angle(node.rotation.y, target_yaw, minf(1.0, dt * 8.0))
		elif dist < 12.0 and state != 3 and state != 5:
			var to_e := Vector2(eye.x - p2.x, eye.z - p2.y)
			if to_e.length_squared() > 0.25:
				node.rotation.y = lerp_angle(node.rotation.y, atan2(-to_e.x, -to_e.y), minf(1.0, dt * 5.0))
		var hop_off := sin(clampf(float(c.hop_y) * 2.0, 0.0, 1.0) * PI) * 0.36
		node.position = Vector3(p2.x, py + hop_off, p2.y)
		# Physical impact recoil lean OR full prone knockdown sprawl aligned to terrain slope & push-up recovery!
		var stag_w := clampf(float(c.hit_stagger) * 1.4, 0.0, 1.0)
		var hlean: Vector2 = c.hit_lean
		if inst:
			var base_sc := Vector3.ONE * (0.965 if inst.scale.x < 0.98 else 1.0)
			if state == 5:
				# Gimbal-lock-free terrain-aligned supine basis (back lies flush against hillside slope, NEVER burying head uphill!)
				var down_w := 1.0 if float(c.down_t) > 0.0 else clampf(float(c.recover_t) / 0.65, 0.0, 1.0)
				var sn_c: Vector3 = world.slope(p2)
				var loc_n := (node.basis.transposed() * sn_c).normalized()
				var spine_dir := (Vector3.BACK - loc_n * Vector3.BACK.dot(loc_n))
				spine_dir = spine_dir.normalized() if spine_dir.length_squared() > 0.01 else Vector3.BACK
				var right_d := loc_n.cross(spine_dir).normalized()
				if right_d.length_squared() < 0.01: right_d = Vector3.RIGHT
				var supine_b := Basis(right_d, spine_dir, -loc_n).orthonormalized()
				var target_b := Basis.IDENTITY.slerp(supine_b, down_w).orthonormalized()
				var cur_b := inst.basis.orthonormalized()
				inst.basis = cur_b.slerp(target_b, minf(1.0, dt * 11.0)).orthonormalized().scaled(base_sc)
				inst.position.y = lerpf(inst.position.y, 0.22 * down_w, minf(1.0, dt * 12.0))
			else:
				var target_b := Basis.from_euler(Vector3(hlean.y * 0.36 * stag_w, 0.0, -hlean.x * 0.32 * stag_w))
				inst.basis = inst.basis.orthonormalized().slerp(target_b, minf(1.0, dt * 14.0)).orthonormalized().scaled(base_sc)
				inst.position.y = lerpf(inst.position.y, 0.0, minf(1.0, dt * 12.0))
		# Drive speed-synced skeletal mocap Idle / Walk / Run clip (calibrated 1.46/3.90 Mixamo stride!)
		if ap and ap.active:
			if ap.callback_mode_process != AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL:
				ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
			var clips: Dictionary = c.clips
			var move_spd := move_v.length()
			var want := "run" if ((state == 2 or move_spd >= 2.6) and move_spd > 0.7 and float(c.hit_stagger) <= 0.0) else ("walk" if (move_spd > 0.22 and float(c.hit_stagger) <= 0.0) else "idle")
			var clip_name: String = String(clips.get(want, ""))
			if not clip_name.is_empty() and String(c.cur_clip) != want:
				c.cur_clip = want
				ap.play(clip_name, 0.20)
			if state == 4 and want == "walk":
				ap.speed_scale = -clampf(move_spd / 1.46, 0.45, 1.2)
			elif want == "run":
				ap.speed_scale = clampf(move_spd / 3.90, 0.75, 1.85)
			elif want == "walk":
				ap.speed_scale = clampf(move_spd / 1.46, 0.55, 1.95)
			else:
				ap.speed_scale = 0.92
			ap.advance(dt)
			if skel:
				var ar: int = int(c.arm_r); var er: int = int(c.elb_r)
				var al: int = int(c.arm_l); var el: int = int(c.elb_l)
				var hb: int = int(c.head_b)
				if state == 5:
					# Prone sprawled arms while knocked down; pushing off ground during recovery!
					var down_w := 1.0 if float(c.down_t) > 0.0 else clampf(float(c.recover_t) / 0.65, 0.0, 1.0)
					if ar >= 0: skel.set_bone_pose_rotation(ar, skel.get_bone_pose_rotation(ar).slerp(Quaternion.from_euler(Vector3(-0.35, 0.25, 0.95)), 0.88 * down_w))
					if al >= 0: skel.set_bone_pose_rotation(al, skel.get_bone_pose_rotation(al).slerp(Quaternion.from_euler(Vector3(-0.35, -0.25, -0.95)), 0.88 * down_w))
				elif state == 4:
					# Classic unmistakable overhead "Hands Up!" surrender W-pose (upper arms raised above shoulders + forearms bent cleanly UPWARD!)
					var trem := sin(time * 22.0 + float(ci)) * 0.05
					if ar >= 0: skel.set_bone_pose_rotation(ar, skel.get_bone_pose_rotation(ar).slerp(Quaternion.from_euler(Vector3(-0.18, 0.18, 0.72 + trem)), 0.94))
					if er >= 0: skel.set_bone_pose_rotation(er, skel.get_bone_pose_rotation(er).slerp(Quaternion.from_euler(Vector3(0.0, 0.35, 1.32)), 0.94))
					if al >= 0: skel.set_bone_pose_rotation(al, skel.get_bone_pose_rotation(al).slerp(Quaternion.from_euler(Vector3(-0.18, -0.18, -0.72 - trem)), 0.94))
					if el >= 0: skel.set_bone_pose_rotation(el, skel.get_bone_pose_rotation(el).slerp(Quaternion.from_euler(Vector3(0.0, -0.35, -1.32)), 0.94))
				elif stag_w > 0.05:
					# Raise both arms defensively to shield face during physical hit stagger!
					if ar >= 0: skel.set_bone_pose_rotation(ar, skel.get_bone_pose_rotation(ar).slerp(Quaternion.from_euler(Vector3(0.45, 0.72, -0.32)), stag_w * 0.85))
					if er >= 0: skel.set_bone_pose_rotation(er, skel.get_bone_pose_rotation(er).slerp(Quaternion.from_euler(Vector3(0.0, 1.55, 0.0)), stag_w * 0.85))
					if al >= 0: skel.set_bone_pose_rotation(al, skel.get_bone_pose_rotation(al).slerp(Quaternion.from_euler(Vector3(0.45, -0.72, 0.32)), stag_w * 0.85))
					if el >= 0: skel.set_bone_pose_rotation(el, skel.get_bone_pose_rotation(el).slerp(Quaternion.from_euler(Vector3(0.0, -1.55, 0.0)), stag_w * 0.85))
				elif state == 2:
					# Panicked fleeing posture: arms raised guarding head with anatomical Y elbow flexion!
					var fl_osc := sin(time * 14.0 + float(ci)) * 0.14
					if ar >= 0: skel.set_bone_pose_rotation(ar, skel.get_bone_pose_rotation(ar).slerp(Quaternion.from_euler(Vector3(0.32, 0.52, 0.48 + fl_osc)), 0.62))
					if er >= 0: skel.set_bone_pose_rotation(er, skel.get_bone_pose_rotation(er).slerp(Quaternion.from_euler(Vector3(0.0, 1.32, 0.0)), 0.62))
					if al >= 0: skel.set_bone_pose_rotation(al, skel.get_bone_pose_rotation(al).slerp(Quaternion.from_euler(Vector3(0.32, -0.52, -0.48 - fl_osc)), 0.62))
					if el >= 0: skel.set_bone_pose_rotation(el, skel.get_bone_pose_rotation(el).slerp(Quaternion.from_euler(Vector3(0.0, -1.32, 0.0)), 0.62))
				elif state == 3:
					# Expressive conversational hand gestures (keep umbrella arm up if raining!)
					var talk_turn := sin(time * 2.2 + float(ci % 2) * PI)
					if talk_turn > 0.1:
						var gest := 0.26 * sin(time * 7.2 + float(ci))
						if ar >= 0: skel.set_bone_pose_rotation(ar, skel.get_bone_pose_rotation(ar).slerp(Quaternion.from_euler(Vector3(0.36, 0.42, 0.16 + gest)), 0.52 * talk_turn))
						if er >= 0: skel.set_bone_pose_rotation(er, skel.get_bone_pose_rotation(er).slerp(Quaternion.from_euler(Vector3(0.0, 1.05 + gest * 0.6, 0.0)), 0.52 * talk_turn))
					if is_storm:
						if al >= 0: skel.set_bone_pose_rotation(al, skel.get_bone_pose_rotation(al).slerp(Quaternion.from_euler(Vector3(0.32, -0.35, 0.82)), 0.85))
						if el >= 0: skel.set_bone_pose_rotation(el, skel.get_bone_pose_rotation(el).slerp(Quaternion.from_euler(Vector3(0.0, -1.38, 0.0)), 0.85))
				elif float(c.greet_t) > 0.05:
					# Friendly raised right-hand wave greeting (keep left hand holding umbrella if raining!)
					var gw := sin(clampf(float(c.greet_t) / 1.45, 0.0, 1.0) * PI)
					var w_osc := sin(time * 10.5 + float(ci)) * 0.24
					if ar >= 0: skel.set_bone_pose_rotation(ar, skel.get_bone_pose_rotation(ar).slerp(Quaternion.from_euler(Vector3(0.32, 0.36, 0.72 + w_osc)), gw * 0.88))
					if er >= 0: skel.set_bone_pose_rotation(er, skel.get_bone_pose_rotation(er).slerp(Quaternion.from_euler(Vector3(0.0, 1.30 + w_osc * 0.45, 0.0)), gw * 0.88))
				# Left-arm umbrella grip is independent of right-hand greet_t so umbrella NEVER floats when waving!
				if is_storm and (state == 0 or state == 3) and stag_w <= 0.05:
					if al >= 0: skel.set_bone_pose_rotation(al, skel.get_bone_pose_rotation(al).slerp(Quaternion.from_euler(Vector3(0.32, -0.35, 0.82)), 0.85))
					if el >= 0: skel.set_bone_pose_rotation(el, skel.get_bone_pose_rotation(el).slerp(Quaternion.from_euler(Vector3(0.0, -1.38, 0.0)), 0.85))
				# Live natural eye-contact head tracking toward player (disabled while knocked down state == 5!)
				if hb >= 0:
					var want_lk := Quaternion.IDENTITY
					if dist < 15.0 and state != 3 and state != 5:
						var head_w := node.global_position + Vector3.UP * 1.48
						var look_pt := eye + Vector3.UP * (1.42 if not driving else 1.15)
						var to_lk := look_pt - head_w
						if to_lk.length_squared() > 0.25:
							var loc_lk := node.global_basis.transposed() * to_lk.normalized()
							if loc_lk.z < 0.40:
								var lk_yaw := clampf(atan2(-loc_lk.x, -loc_lk.z), -0.52, 0.52)
								var lk_pitch := clampf(asin(clampf(loc_lk.y, -0.55, 0.62)), -0.28, 0.42)
								want_lk = Quaternion.from_euler(Vector3(lk_pitch, lk_yaw, 0.0))
					var cur_lk: Quaternion = c.get("head_q", Quaternion.IDENTITY)
					cur_lk = cur_lk.slerp(want_lk, 1.0 - exp(-dt * 8.5))
					c["head_q"] = cur_lk
					if absf(cur_lk.w) < 0.9999:
						skel.set_bone_pose_rotation(hb, skel.get_bone_pose_rotation(hb) * cur_lk)
		var in_int_c := false
		if is_storm and world.has_meta("interiors_ref"):
			var ir_u = world.get_meta("interiors_ref")
			if ir_u and ir_u.visible and ir_u.is_inside_any(pos3 + Vector3.UP * 0.6):
				in_int_c = true
		var umb_n: Node3D = c.get("umbrella", null)
		if is_instance_valid(umb_n):
			var show_umb := is_storm and not in_int_c and (state == 0 or state == 3) and float(c.hit_stagger) <= 0.0 and dist < 92.0
			umb_n.visible = show_umb
			if show_umb:
				umb_n.position = Vector3(-0.18, 1.22 + sin(time * 7.5 + float(ci)) * 0.015, -0.28)
				umb_n.rotation.x = -0.10 + sin(time * 2.4 + float(ci)) * 0.03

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

	# 4. Tick Smashable Coastal Streetlamps + Smooth Dusk/Night Lantern Fade!
	var lamp_glow := clampf((0.54 - world.light_level) / 0.24, 0.0, 1.0)
	for lp in lamps:
		var n: Node3D = lp.node
		if not lp.broken:
			var lit := lamp_glow > 0.02 and Vector3(lp.home).distance_squared_to(eye) < 260.0 * 260.0
			(lp.bulb as Node3D).visible = lit
			(lp.halo as Node3D).visible = lit
			if lit:
				(lp.halo as Node3D).scale = Vector3(1.0, 0.45 + 0.55 * lamp_glow, 1.0)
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

	# 5. Tick 4-Car Midnight Neon Drift Crew (Cruises Coastal Highway at Dusk/Night — slope-aligned & smooth distant dawn despawn!)
	var total_len: float = world.track.get_baked_length()
	for mc in neon_crew:
		var cn: Node3D = mc.node
		if not is_night:
			if cn.visible and cn.position.distance_squared_to(eye) > 135.0 * 135.0:
				cn.visible = false
			elif not cn.visible:
				continue
		else:
			cn.visible = true
		mc.dist = fposmod(float(mc.dist) + float(mc.spd) * dt, total_len)
		var p0: Vector2 = world.track.sample_baked(float(mc.dist))
		var p1: Vector2 = world.track.sample_baked(fposmod(float(mc.dist) + 5.0, total_len))
		var fwd2 := (p1 - p0).normalized()
		var right2 := Vector2(fwd2.y, -fwd2.x)
		var pos2 := p0 + right2 * float(mc.lane)
		var g_my := float(world.height(pos2))
		var ref_my := minf(120.0, maxf(g_my, cn.position.y) + 2.5)
		var d_my := float(world.deck_height(pos2, ref_my))
		var gh := maxf(g_my, d_my)
		var n_my: Vector3 = ((world.deck_normal(pos2, ref_my) as Vector3) if d_my > g_my - 0.5 else (world.slope(pos2) as Vector3)).normalized()
		var pos3 := Vector3(pos2.x, gh + 0.06, pos2.y)
		cn.position = pos3
		var f3_m := Vector3(fwd2.x, 0.0, fwd2.y).normalized()
		var r3_m := f3_m.cross(n_my).normalized()
		if r3_m.length_squared() < 0.01: r3_m = Vector3(right2.x, 0.0, right2.y).normalized()
		var sf3_m: Vector3 = n_my.cross(r3_m).normalized()
		cn.basis = Basis(r3_m, n_my, -sf3_m)
		if fx_ref and pos3.distance_squared_to(eye) < 120.0 * 120.0 and rng.randf() < dt * 8.0:
			fx_ref.burst(pos3 + Vector3(-fwd2.x * 1.9, 0.25, -fwd2.y * 1.9), String(mc.neon), 2, 0.45)

func _pick_ambient_line(is_night := false) -> String:
	if world.map_id == world.MapId.DESERT and rng.randf() < 0.72:
		return IDLE_LINES_DESERT[rng.randi() % IDLE_LINES_DESERT.size()]
	if world.map_id == world.MapId.FROST and rng.randf() < 0.72:
		return IDLE_LINES_FROST[rng.randi() % IDLE_LINES_FROST.size()]
	if is_night and rng.randf() < 0.65:
		return IDLE_LINES_NIGHT[rng.randi() % IDLE_LINES_NIGHT.size()]
	if IDLE_LINES_WEATHER.has(world.weather) and rng.randf() < 0.55:
		var wl: Array = IDLE_LINES_WEATHER[world.weather]
		return String(wl[rng.randi() % wl.size()])
	return IDLE_LINES_GENERAL[rng.randi() % IDLE_LINES_GENERAL.size()]
