extends Node3D

const Island = preload("res://island.gd")
const Arena = preload("res://arena.gd")
const Duo = preload("res://duo.gd")
const Party = preload("res://party.gd")
const Pilot = preload("res://pilot.gd")
const Motor = preload("res://locomotion.gd")
const BODY_RADIUS = Motor.RADIUS
const DASH_COST = Motor.DASH_COST
const DASH_COOLDOWN = Motor.DASH_COOLDOWN
const DASH_BUFFER = Motor.DASH_BUFFER
const CAMERA_RADIUS = .21
const Avatar = preload("res://avatar.gd")
const Vehicle = preload("res://vehicle.gd")
const Boat = preload("res://boat.gd")
const Encounters = preload("res://encounters.gd")
const Effects = preload("res://effects.gd")
const Sound = preload("res://sound.gd")
const Progress = preload("res://progress.gd")
const Royale = preload("res://royale.gd")
const Events = preload("res://events.gd")
const HUD = preload("res://hud.gd")
enum Mode { TITLE, PLAY, PAUSE, MAP, DOWN, WIN, LOBBY, PARTY, STUDIO, GARAGE }
const UPGRADES = [
	{"id": "w0", "slot": 0, "cost": 120, "cat": "兵器淬炼", "name": "流岚刀 · 二阶「居合残月」", "desc": "斩击范围 +20%，终结技与时空反击挥出 15m 黄金月牙风刃"},
	{"id": "w1", "slot": 1, "cost": 120, "cat": "兵器淬炼", "name": "星弦弓 · 二阶「三矢追风」", "desc": "每次拉弓齐射三道光矢扇面，高空压制与爆发倍增"},
	{"id": "w2", "slot": 2, "cost": 120, "cat": "兵器淬炼", "name": "惊雷拳 · 二阶「雷暴连击」", "desc": "破韧效率 +35%，重击必定触发雷弧连锁感电"},
	{"id": "w3", "slot": 3, "cost": 120, "cat": "兵器淬炼", "name": "脉冲连铳 · 二阶「超频贯通」", "desc": "射速 +28%，释放金蓝高能脉冲束，伤害提升 22%"},
	{"id": "nitro", "slot": -1, "cost": 100, "cat": "赤隼车库", "name": "双涡轮氮气增压套件", "desc": "超频极速 +16%，氮气自动恢复速度提升 48%"},
	{"id": "drift", "slot": -1, "cost": 90, "cat": "赤隼车库", "name": "赛用漂移抓地悬挂", "desc": "弯道甩尾更敏锐，漂移氮气充能效率提升 50%"},
	{"id": "aero", "slot": -1, "cost": 110, "cat": "赤隼车库", "name": "飞翼矢量推进引擎", "desc": "F 键展翼飞行巡航极速与爬升率提升 30%"},
]
var mode := Mode.TITLE
var before_lobby := Mode.TITLE
var duo: Duo
var party := Party.new()
var royale: Royale
var events: Events
var world := Island.new()
var arena := world.arena
var exploration: Encounters
var return_state := {}
var hero: Avatar
var car: Vehicle
var boat: Boat
var duel := Encounters.new()
var fx: Effects
var sound: Sound
var progress := Progress.new()
var preferences := ConfigFile.new()
var preferences_error: Error = OK
var settings_saved := true
var camera: Camera3D
var hud: HUD
var shadow: Node3D
var spirit: Node3D
var spirit_wings: Array[Node3D] = []
var spirit_ring: Node3D
var spirit_pos := Vector3.ZERO
var keys := {}
var space_held := false
var pos := Island.START
var velocity := Vector2.ZERO
var vertical := 0.
var altitude := 0.
var grounded := true
var gliding := false
var swimming := false
var driving := false
var boating := false
var photo_mode := false
var photo_filter := 0
var photo_ui := true
var photo_fov := 52.0
var photo_yaw := 0.0
var photo_pitch := 0.0
var photo_pos := Vector3.ZERO
var photo_flash := 0.0
var _saved_cam_xf := Transform3D.IDENTITY
var _saved_cam_fov := 55.0
const PHOTO_FILTERS = ["原色晴空", "日系青橙胶片", "赛博霓虹暗调", "黑金电影大片"]
var aim := false
var fire := false
var hp := 100.
var stamina := 100.
var invulnerable := 0.
var evade_cooldown := 0.
var bullet_time := 0.
var counter_ready := 0.
var near_miss_cd := {}
var stunt_toast := ""
var stunt_toast_time := 0.
var stunt_toast_col := Color("84ffeb")
var recovery := 0.
var coyote := 0.
var jump_buffer := 0.
var dodge := 0.
var dodge_cooldown := 0.
var queued_dash := Vector2.ZERO
var dash_dir := Vector2.UP
var exhausted := false
var footstep := 0.
var left_foot := false
var horn_cd := 0.
var yaw := 0.
var pitch := -.131
var recoil_pitch := 0.
var sensitivity := .00275
var mouse_idle := 0.
var look_ready_tick := 0
var boom := 3.88
var shake := 0.
var reduced_motion := false
var freeze := 0.
var red_edge := 0.
var hit_from := Vector2.ZERO
var hide_ui := false
var clock := 0.
var title_clock := 0.
var intro_blend := 0.
var intro_from_xf := Transform3D.IDENTITY
var intro_from_fov := 46.
var notice := ""
var notice_time := 0.
var notice_mode := Mode.PLAY
var warp_alpha := 0.0
var warp_title := ""
var warp_tip := ""
var pause_tab := 0
var overdrive_timer := 0.0
var aegis_cd := 0.0
var core_proc_flash := 0.0
var damage_arcs: Array[Dictionary] = []
var garage_orbit := 0.56
var garage_drag := false
var garage_paint_name := "赤焰红 · 原厂漆"
var boss_intro_timer := 0.0
var boss_intro_title := ""
var boss_intro_sub := ""
var boss_intro_col := Color("64f4ff")
var ach_toast_timer := 0.0
var ach_toast_title := ""
var ach_toast_sub := ""
var ach_toast_reward := 0
var _ach_check_acc := 0.0
const ACHIEVEMENTS = [
	{"name": "御风初行", "desc": "点亮任意风塔", "reward": 80},
	{"name": "赤隼音障", "desc": "极速突破 185 KM/H", "reward": 80},
	{"name": "空域翼行", "desc": "展开 VTOL 飞翼升空", "reward": 80},
	{"name": "碧海潜行", "desc": "潜入沉月水母湾", "reward": 80},
	{"name": "连段宗师", "desc": "达成 S 苍穹连段评价", "reward": 100},
	{"name": "穿环王者", "desc": "达成 3 连苍穹穿环", "reward": 100},
	{"name": "外海弑神", "desc": "击败外岛镇岛领主", "reward": 150},
	{"name": "风晶寻秘", "desc": "收集 8 枚风晶", "reward": 100},
	{"name": "极速星轨", "desc": "测速点斩获三星", "reward": 100},
	{"name": "苍穹吃鸡", "desc": "30人吃鸡模式夺冠", "reward": 200},
]
const CORE_BUILDS = [
	{"name": "霜雷连锁", "short": "爆头/终结/弹反触发 16m 闪电链 (55%)", "col": "64f4ff"},
	{"name": "破甲虹吸", "short": "弹反/破韧/击破回 22 血 + 清零瞬步", "col": "5ef2a8"},
	{"name": "疾风超载", "short": "闪避/滑翔后 4s 伤害 +18% · 攻速 +32%", "col": "ffcf5c"},
	{"name": "苍穹铁壁", "short": "低血受击震退周边守卫 + 25% 减伤", "col": "c88aff"},
]
const WARP_TIPS = [
	"提示：在海上游泳时按 V 可随时召唤苍穹快艇，直航 5 座外海大陆与镇岛领主",
	"提示：赤沙古国沙暴期间滑翔可获得 +68% 顺风加速，冲上峡谷跳台飞跃赢取赏金",
	"提示：霜渊极境拥有极光夜空与低附着冰面漂移，按 P 键可随时进入风屿摄影模式",
]
var region := ""
var region_time := 0.
var checkpoint_ring: Node3D
var racing := false
var gate := 0
var lap_time := 0.
var away_time := 0.
var race_route := PackedVector2Array()
var shards: Array[Node3D] = []
var goal := 0
var pin := Vector2.INF
var headless_test := false
var performance_mode := false
var follow_height := 0.
var shoulder_offset := 0.
var view_from := Transform3D.IDENTITY
var view_to := Transform3D.IDENTITY
var pivot_from := Vector3.ZERO
var pivot_to := Vector3.ZERO
var zoom_from := 55.
var zoom_to := 55.
var view_tick := -1
var look_tick := -10
var camera_boxes: Array[AABB] = []
var unstuck_cooldown := 0.
var preview_slot := Avatar.ORBIT
var preview_yaw := PI-.51
var preview_drag := false
var city_buff_timer := 0.
var _bump_cd := 0.

func _ready():
	add_child(world)
	party.name = "Party"
	var args := OS.get_cmdline_user_args()
	if DisplayServer.get_name()=="headless" and "--match-server" in args:
		headless_test = true
		add_child(party)
		party.serve(args)
		return
	duo = Duo.new()
	hero = Avatar.new()
	car = Vehicle.new()
	fx = Effects.new()
	sound = Sound.new()
	camera = Camera3D.new()
	hud = HUD.new()
	progress.read()
	world.build()
	add_child(fx)
	add_child(car)
	boat = Boat.new()
	add_child(boat)
	sync_mods()
	add_child(sound)
	load_preferences()
	add_child(hero)
	hero.terrain = world
	shadow = world.art.blob(self,Vector2(1.11,.98))
	add_child(camera)
	for offset: Vector2 in Arena.COVER:
		var extent := Arena.HALF+Vector2.ONE*CAMERA_RADIUS
		var low := Arena.CENTER+offset-extent
		camera_boxes.append(AABB(Vector3(low.x,Arena.FLOOR,low.y),Vector3(extent.x*2.,Arena.TOP+.12,extent.y*2.)))
	get_viewport().size_changed.connect(_on_viewport_resized)
	sync_render_scale()
	camera.current = true
	camera.near = .18
	camera.far = 9600.
	camera.fov = 58.
	duel.prepare(self)
	for i in progress.lit: mark_lit(i)
	make_shards()
	checkpoint_ring = world.art.node(self)
	checkpoint_ring.add_child(preload("res://assets/scifi/checkpoint_gate.glb").instantiate())
	checkpoint_ring.visible = false
	car.park(world,Island.START+Vector2(5.68,-4.55),.24)
	boat.dock(world, Vector2(-68.0, 405.0), -0.55)
	relocate(Island.START)
	hp = max_hp()
	build_spirit()
	portrait()
	frame_title()
	reset_physics_interpolation()
	var layer := CanvasLayer.new()
	add_child(layer)
	hud.game = self
	layer.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	duo.name = "Duo"
	add_child(duo)
	add_child(party)
	royale = Royale.new()
	royale.name = "Royale"
	add_child(royale)
	events = Events.new()
	add_child(events)
	events.setup(self)
	next_goal()
	if progress.read_error!=OK: notify("原存档无法读取，本次不覆盖存档",6.)
	elif preferences_error!=OK: notify("原设置无法读取，更改仅本次有效",6.)
	print("Skywake | ready · terrain ",Island.EDGE*2.,"m · circuit ",roundi(world.track.get_baked_length()),"m · ",duel.foes.size()," guardians")

func build_spirit():
	spirit = world.art.node(self)
	spirit.name = "WindSpirit"
	spirit.scale = Vector3.ONE * .36
	# Sleek Carbon-Titanium Telemetry Micro-Drone with Glowing Cyan Optical Core (ZERO bland grey ball!)
	var drone: Node3D = preload("res://assets/props/recon_drone.glb").instantiate()
	var shell_m := StandardMaterial3D.new()
	shell_m.albedo_color = Color(0.14, 0.20, 0.28)
	shell_m.metallic = 0.78
	shell_m.roughness = 0.24
	shell_m.clearcoat_enabled = true
	shell_m.clearcoat = 0.90
	var glow_m := StandardMaterial3D.new()
	glow_m.albedo_color = Color("5ef8ff")
	glow_m.emission_enabled = true
	glow_m.emission = Color("5ef8ff")
	glow_m.emission_energy_multiplier = 3.2
	for mi_n in drone.find_children("*", "MeshInstance3D", true, false):
		var mi := mi_n as MeshInstance3D
		if not mi or not mi.mesh: continue
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for s in mi.mesh.get_surface_count():
			var sm := mi.mesh.surface_get_material(s)
			var sn := sm.resource_name.to_lower() if sm else ""
			if "glow" in sn or "eye" in sn or "lens" in sn or "light" in sn:
				mi.set_surface_override_material(s, glow_m)
			else:
				mi.set_surface_override_material(s, shell_m)
	var eye_orb: MeshInstance3D = world.art.piece(spirit, "orb", Vector3(0.0, 0.08, -0.45), Vector3(0.24, 0.24, 0.14), "68f8ff", 3.6)
	var halo_ring: MeshInstance3D = world.art.piece(spirit, "ring", Vector3(0.0, 0.06, 0.0), Vector3(1.15, 0.10, 1.15), "5ef4eb", 2.2)
	eye_orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	halo_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spirit.add_child(drone)
	spirit_ring = halo_ring
	spirit_pos = hero.position + Vector3(1.05, 1.55, 0.42)
	spirit.position = spirit_pos

func tick_spirit(dt: float):
	if not spirit: return
	# Keep iconic title framing clean & uncluttered; spirit accompanies the player during active world exploration!
	var active_vis := mode==Mode.PLAY and not arena.visible and not party.active and (driving or boating or hero.visible)
	spirit.visible = active_vis
	if not active_vis: return
	var t := world.time
	var goal_pos := hero.position+Vector3(.82,1.68,.38)
	var face_yaw := hero.rotation.y
	if mode==Mode.TITLE:
		goal_pos = hero.position+Vector3(1.12,1.82+sin(t*2.1)*.09,-.65)
		face_yaw = .18
	elif driving:
		var right := car.basis.x
		var back := car.basis.z
		var hover := 2.75 if car.aero_mode else 2.55
		goal_pos = car.position - right * 3.65 + Vector3.UP * (hover + sin(t * 3.2) * 0.20) - back * 0.75
		face_yaw = car.yaw
	elif gliding:
		goal_pos = hero.wing_tip(1)+Vector3(.75,.38+sin(t*3.8)*.16,-.35)
		face_yaw = hero.rotation.y
	else:
		var right := Vector3(cos(hero.rotation.y),0.,-sin(hero.rotation.y))
		var fwd := Vector3(-sin(hero.rotation.y),0.,-cos(hero.rotation.y))
		goal_pos = hero.position+right*1.18+fwd*.45+Vector3.UP*(1.76+sin(t*2.6)*.14)
	var lag := 1. if dt<=0. else 1.-exp(-dt*(11. if driving or gliding else 6.5))
	spirit_pos = spirit_pos.lerp(goal_pos,lag)
	spirit.position = spirit_pos
	spirit.rotation.y = lerp_angle(spirit.rotation.y,face_yaw,lag)
	spirit.rotation.z = sin(t*2.4)*.11
	if spirit_ring: spirit_ring.rotation.y += dt*1.85
	var flap := sin(t*(11. if gliding or driving else 6.2))*(.34 if gliding or driving else .22)
	for i in spirit_wings.size():
		var side := i*2.-1.
		spirit_wings[i].rotation.z = side*(.14+flap)
		spirit_wings[i].rotation.y = -side*.24

func frame_title(dt := 0.):
	# Seamless 10-second+ cinematic coastal dolly sweep framing iconic anime hero, flowing scarf, Ferrari GT, bay & skyline!
	if dt <= 0.: title_clock = 0.
	else: title_clock += dt
	var sweep := sin(title_clock * 0.32)
	var drift_y := sin(title_clock * 0.48) * 0.16
	var cam_pos := hero.position + Vector3(-1.42 + sweep * 0.48, 1.54 + drift_y, 3.22 + (1.0 - cos(title_clock * 0.32)) * 0.34)
	var look_target := hero.position + Vector3(0.76, 1.18, -1.45)
	camera.transform = Transform3D(Basis.looking_at((look_target - cam_pos).normalized(), Vector3.UP), cam_pos)
	camera.fov = 44.0 + sweep * 1.8
	if dt <= 0.:
		for bot in duel.foes: bot.visible = false
	tick_spirit(dt)

func portrait():
	hero.rotation.y = .32
	hero.charm.visible = true
	hero.back.visible = true
	hero.animate(.04,0.,false,false,false,0.,0,0.,0.)
	hero.reset_physics_interpolation()

func change_runner():
	rebuild_runner(1-hero.runner,hero.outfit,hero.finish)
	remember("runner",hero.runner)

func exit_boat_force():
	if not boating: return
	boating = false
	if boat:
		boat.set_pilot(false)
		boat.speed = 0.0
	hero.visible = true
	shadow.visible = true

func change_map(next_id: int):
	var target_id := posmod(next_id, Island.MAP_NAMES.size())
	if world and world.map_id == target_id: return
	exit_boat_force()
	driving = false
	if car: car.set_driver(false)
	var old_world := world
	if old_world:
		remove_child(old_world)
		old_world.queue_free()
	clear_battle()
	for s in shards:
		if is_instance_valid(s): s.queue_free()
	shards.clear()
	world = Island.new()
	world.map_id = target_id
	arena = world.arena
	add_child(world)
	move_child(world, 0)
	world.build()
	if target_id == Island.MapId.DESERT:
		world.set_weather(Island.Weather.CLEAR)
		world.set_hour(15.65)
	elif target_id == Island.MapId.FROST:
		world.set_weather(Island.Weather.AURORA)
		world.set_hour(20.55)
	else:
		world.set_weather(Island.Weather.CLEAR)
		world.set_hour(8.35)
	world.set_detail(performance_mode)
	hero.terrain = world
	duel = Encounters.new()
	duel.prepare(self)
	for i in progress.lit: mark_lit(i)
	make_shards()
	car.park(world, Island.START + Vector2(5.68, -4.55), .24)
	if boat: boat.dock(world, Vector2(-68.0, 405.0), -0.55)
	if events: events.rebuild()
	relocate(Island.START)
	warp_title = Island.MAP_NAMES[target_id]
	warp_tip = WARP_TIPS[target_id % WARP_TIPS.size()]
	warp_alpha = 1.35
	portrait()
	frame_title()
	camera.reset_physics_interpolation()
	next_goal()
	sound.play("orb", -11., 1.08)
	notify("已切换世界  ·  " + Island.MAP_NAMES[target_id], 2.8)
	hud.queue_redraw()

func rebuild_runner(runner: int, outfit: int, finish: int):
	var previous := hero
	hero = Avatar.new()
	hero.runner = runner
	hero.outfit = outfit
	hero.finish = finish
	hero.terrain = world
	hero.position = previous.position
	previous.visible = false
	previous.queue_free()
	add_child(hero)
	duel.hero = hero
	hero.set_tier2(progress.has_weapon_tier2(hero.selected))
	if mode==Mode.STUDIO: preview_pose()
	else: portrait()
	sound.play("orb",-14.)
	hud.queue_redraw()

func preview_pose():
	hero.rotation.y = preview_yaw
	hero.charm.visible = false
	hero.equip(preview_slot)
	hero.animate(.04,0.,false,false,true,0.,0,0.,0.)
	hero.reset_physics_interpolation()
	frame_studio()

func open_studio():
	switch(Mode.STUDIO)
	world.preview_ground(true)
	preview_drag = false
	preview_pose()

func _on_viewport_resized():
	sync_render_scale()
	frame_studio()

func sync_render_scale():
	var vp := get_viewport()
	if not vp: return
	var phys_w := float(vp.size.x)
	if phys_w > 1600.0 and not headless_test:
		# On 2x Retina displays (2560x1440 / 3456x2234), clean Bilinear + FXAA (NO FSR1 sharpening flicker, NO Metal MSAA fence timeout!)
		var cap_w := 1200.0 if performance_mode else 1536.0
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		vp.scaling_3d_scale = clampf(cap_w / phys_w, 0.50, 0.72 if performance_mode else 1.0)
		vp.msaa_3d = Viewport.MSAA_DISABLED
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
		vp.use_taa = false
	else:
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		vp.scaling_3d_scale = .72 if performance_mode else 1.
		vp.msaa_3d = Viewport.MSAA_DISABLED if performance_mode else Viewport.MSAA_2X
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
		vp.use_taa = false

func frame_studio(dt := 0.):
	if mode!=Mode.STUDIO: return
	var viewport_size := get_viewport().get_visible_rect().size
	if viewport_size.x<=0. or viewport_size.y<=0.: return
	camera.fov = 39.
	camera.rotation = Vector3.ZERO
	var focal := viewport_size.y*.5/tan(deg_to_rad(camera.fov*.5))
	var left := maxf(0.,viewport_size.x*.5-hud.studio_button(0).end.x-24.)/focal
	var right := maxf(.1,viewport_size.x*.5-28.)/focal
	var vertical_margin := maxf(.1,viewport_size.y*.5-32.)/focal
	var left_limit := -.85
	var right_limit := 1.
	var distance := 3.56*maxf(1.,1.65/viewport_size.aspect())
	for part in hero.gear[preview_slot].get_children():
		if not part is MeshInstance3D: continue
		var box: AABB = part.get_aabb()
		var transform: Transform3D = part.global_transform
		transform.origin -= hero.position
		for corner in 8:
			var point := transform*box.get_endpoint(corner)
			left_limit = minf(left_limit,point.x-left*point.z)
			right_limit = maxf(right_limit,point.x+right*point.z)
			distance = maxf(distance,point.z+absf(point.y-1.03)/vertical_margin)
	distance = maxf(distance,(right_limit-left_limit)/(left+right))
	var offset := -.86*maxf(1.,viewport_size.aspect()*9./16.)
	if dt>0.:
		var previous := camera.position-hero.position
		distance = maxf(distance,previous.z-dt*2.)
		offset = move_toward(previous.x,offset,dt*1.6)
	offset = clampf(offset,right_limit-distance*right,left_limit+distance*left)
	camera.position = hero.position+Vector3(offset,1.03,distance)
	if dt==0.: camera.reset_physics_interpolation()

func studio_input(event: InputEvent):
	var key := KEY_NONE
	if event is InputEventKey and event.pressed and not event.echo:
		key = event.physical_keycode if event.physical_keycode else event.keycode
	elif event is InputEventMouseMotion and preview_drag:
		preview_yaw += event.relative.x*.011
	elif event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_LEFT:
			preview_drag = false
			if not event.pressed: return
			for index in HUD.STUDIO_KEYS.size():
				if hud.studio_button(index).has_point(event.position): key = HUD.STUDIO_KEYS[index]
			preview_drag = key==KEY_NONE
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			key = KEY_RIGHT if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else KEY_LEFT
	if key in [KEY_ENTER,KEY_ESCAPE,KEY_Y]:
		world.preview_ground(false)
		hero.equip(0)
		portrait()
		frame_title()
		camera.reset_physics_interpolation()
		switch(Mode.TITLE)
	elif key==KEY_P: change_runner()
	elif key==KEY_C:
		rebuild_runner(hero.runner,(hero.outfit+1)%Avatar.OUTFITS.size(),hero.finish)
		remember("outfit",hero.outfit)
	elif key==KEY_R:
		rebuild_runner(hero.runner,hero.outfit,(hero.finish+1)%Avatar.FINISHES.size())
		remember("finish",hero.finish)
	elif key in [KEY_LEFT,KEY_RIGHT] or key in range(KEY_1,KEY_8+1):
		preview_slot = key-KEY_1 if key in range(KEY_1,KEY_8+1) else posmod(preview_slot+(-1 if key==KEY_LEFT else 1),Avatar.NAMES.size())
		hero.equip(preview_slot)
		frame_studio()
	elif key in [KEY_A,KEY_D]: preview_yaw += PI*.25*(-1 if key==KEY_A else 1)

func max_hp() -> float:
	if royale and royale.active: return 100.
	if party.active: return Pilot.LIFE
	if arena.visible and arena.match_id==Arena.Match.DUO: return Duo.Trial.HEALTH
	return 100.+floorf(progress.shards.size()/3.)*6.

func focus() -> Vector3:
	return Vector3(pos.x,altitude+1.04,pos.y)

func obscures_player(center: Vector3) -> bool:
	var nearest := Geometry3D.get_closest_point_to_segment(center,camera.position,focus())
	return center.distance_squared_to(nearest)<.95

func notify(text: String, duration := 2.8):
	notice = text
	notice_time = duration
	notice_mode = mode
	if is_node_ready() and hud: hud.queue_redraw()

func sync_mods():
	if not car: return
	car.nitro_mod = progress.car_mod("nitro")
	car.drift_mod = progress.car_mod("drift")
	car.aero_mod = progress.car_mod("aero")

func award_credits(amount: int, label := "", show_toast := true, col := Color("ffdc86")):
	if amount <= 0 or party.active or arena.visible: return
	progress.credits += amount
	if show_toast and not label.is_empty():
		stunt_toast = "%s   +%d 币" % [label, amount]
		stunt_toast_time = 2.6
		stunt_toast_col = col
		if is_node_ready() and hud: hud.queue_redraw()

func upgrade_owned(idx: int) -> bool:
	if idx < 0 or idx >= UPGRADES.size(): return false
	var item: Dictionary = UPGRADES[idx]
	var slot: int = int(item.slot)
	if slot >= 0: return progress.has_weapon_tier2(slot)
	return progress.car_mod(String(item.id)) > 0

func buy_upgrade(idx: int):
	if idx < 0 or idx >= UPGRADES.size(): return
	if upgrade_owned(idx):
		notify("已装配此项改装", 1.6)
		return
	var item: Dictionary = UPGRADES[idx]
	var cost: int = int(item.cost)
	if progress.credits < cost:
		sound.play("buzz", -16., 0.85)
		notify("风屿币不足  ·  还差 %d 币（拾取风晶 / 擦车 / 破韧 / 解密获取）" % (cost - progress.credits), 2.4)
		return
	progress.credits -= cost
	var slot: int = int(item.slot)
	if slot >= 0:
		if not progress.weapon_tiers.has(slot): progress.weapon_tiers.append(slot)
	else:
		progress.car_mods[String(item.id)] = 1
	sync_mods()
	hero.set_tier2(progress.has_weapon_tier2(hero.selected))
	sound.play("upgrade", -8.)
	fx.pulse(car.position + Vector3.UP * 0.8 if (driving or mode == Mode.GARAGE) else hero.position + Vector3.UP * 1.1, "ffdc86", 6.5)
	if mode == Mode.GARAGE:
		fx.burst(car.position + Vector3.UP * 1.1, "ffdc86", 22, 1.35)
	notify("改装完成  ·  " + String(item.name), 2.8)
	save()
	hud.queue_redraw()

func select_core_build(idx: int):
	if idx < 0 or idx >= CORE_BUILDS.size(): return
	progress.core_build = idx
	var cb: Dictionary = CORE_BUILDS[idx]
	sound.play("upgrade", -10., 1.15)
	fx.pulse(hero.position + Vector3.UP * 1.1, String(cb.col), 5.2)
	notify("切换共鸣核心 · %s  (%s)" % [String(cb.name), String(cb.short)], 2.8)
	save()
	hud.queue_redraw()

func trigger_boss_intro(title_txt: String, sub_txt: String, col: Color):
	if headless_test: return
	boss_intro_title = title_txt
	boss_intro_sub = sub_txt
	boss_intro_col = col
	boss_intro_timer = 2.6

func unlock_achievement(id: int):
	if headless_test or party.active or arena.visible: return
	if id < 0 or id >= ACHIEVEMENTS.size() or id in progress.achievements: return
	progress.achievements.append(id)
	var a: Dictionary = ACHIEVEMENTS[id]
	var rw: int = int(a.reward)
	progress.credits += rw
	ach_toast_title = String(a.name)
	ach_toast_sub = String(a.desc)
	ach_toast_reward = rw
	ach_toast_timer = 3.4
	sound.play("upgrade", -8., 1.18)
	sound.play("orb", -10., 1.35)
	save()
	if is_node_ready() and hud: hud.queue_redraw()

func _check_achievements(dt: float):
	if headless_test or arena.visible or party.active or (royale and royale.active): return
	_ach_check_acc += dt
	if _ach_check_acc < 0.45: return
	_ach_check_acc = 0.0
	if not progress.lit.is_empty(): unlock_achievement(0)
	if driving and absf(car.speed) * 3.6 >= 185.0: unlock_achievement(1)
	if driving and car.aero_mode and car.position.y > world.height(car.flat()) + 14.0: unlock_achievement(2)
	if world.underwater_active: unlock_achievement(3)
	if duel and duel.style_rank >= 3: unlock_achievement(4)
	if events and events.ring_combo >= 3: unlock_achievement(5)
	if events and not events.defeated_bosses.is_empty(): unlock_achievement(6)
	if progress.shards.size() >= 8: unlock_achievement(7)
	for sp in progress.speed_best:
		if sp >= 185:
			unlock_achievement(8)
			break

func open_garage():
	if arena.visible or party.active or racing: return
	sound.play("click", -13., 1.15)
	garage_orbit = car.yaw + 0.58
	garage_drag = false
	car.visible = true
	if not driving and car.position.distance_to(hero.position) > 48.0:
		var spot := safe_spot(pos, 2.2, 6.2)
		if spot.is_finite(): car.park(world, spot, yaw + 0.45)
	switch(Mode.GARAGE)
	frame_garage(0.0)

func frame_garage(dt := 0.0):
	if mode != Mode.GARAGE or not car: return
	if not garage_drag:
		garage_orbit = wrapf(garage_orbit + dt * 0.28, -PI, PI)
	var dist := 6.35
	var cam_dir := Vector3(sin(garage_orbit), 0.0, cos(garage_orbit))
	var right_v := Vector3(cos(garage_orbit), 0.0, -sin(garage_orbit))
	var focus_pt := car.position + Vector3.UP * 0.92 - right_v * 1.35
	var cam_pos := focus_pt + cam_dir * dist + Vector3.UP * 1.28
	var gh := world.height(Vector2(cam_pos.x, cam_pos.z)) + 0.55
	cam_pos.y = maxf(cam_pos.y, gh)
	camera.transform = Transform3D(Basis.looking_at((focus_pt - cam_pos).normalized(), Vector3.UP), cam_pos)
	camera.fov = 38.0
	if car: car.illumination(world.light_level)

func garage_paint_catalog() -> Array[Dictionary]:
	var factory := [
		{"hex": Vehicle.PAINTS[0], "name": "赤焰红 · 原厂漆", "unlocked": true, "boss": ""},
		{"hex": Vehicle.PAINTS[1], "name": "极地白 · 原厂漆", "unlocked": true, "boss": ""},
		{"hex": Vehicle.PAINTS[2], "name": "沧澜青 · 原厂漆", "unlocked": true, "boss": ""},
		{"hex": Vehicle.PAINTS[3], "name": "星夜黑 · 原厂漆", "unlocked": true, "boss": ""},
	]
	var out: Array[Dictionary] = []
	for f in factory: out.append(f)
	if events:
		for ob in events.outer_bosses:
			out.append({
				"hex": String(ob.paint),
				"name": String(ob.paint_name),
				"unlocked": bool(ob.defeated),
				"boss": String(ob.name),
			})
	return out

func select_garage_paint(idx: int):
	var cat := garage_paint_catalog()
	if idx < 0 or idx >= cat.size(): return
	var item: Dictionary = cat[idx]
	if not bool(item.unlocked):
		sound.play("buzz", -16., 0.85)
		notify("未解锁传奇漆面 · 击败外岛领主「%s」解锁" % String(item.boss), 2.6)
		return
	if idx < Vehicle.PAINTS.size():
		car.color_index = idx
		car.apply_paint()
	else:
		car.apply_custom_paint(String(item.hex))
	garage_paint_name = String(item.name)
	sound.play("orb", -10., 1.22)
	fx.pulse(car.position + Vector3.UP * 0.75, String(item.hex), 5.8)
	fx.burst(car.position + Vector3.UP * 1.0, String(item.hex), 18, 1.15)
	hud.queue_redraw()

func garage_input(event: InputEvent):
	if event is InputEventMouseMotion and garage_drag:
		garage_orbit = wrapf(garage_orbit - event.relative.x * 0.0085, -PI, PI)
		return
	var key := KEY_NONE
	if event is InputEventKey and event.pressed and not event.echo:
		key = event.physical_keycode if event.physical_keycode else event.keycode
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if not event.pressed:
			garage_drag = false
			return
		if hud.garage_close_rect().has_point(event.position):
			key = KEY_ESCAPE
		elif not hud.garage_panel_rect().has_point(event.position):
			garage_drag = true
			return
		else:
			var cat := garage_paint_catalog()
			for pi in cat.size():
				if hud.garage_paint_rect(pi).has_point(event.position):
					select_garage_paint(pi)
					return
			for ci in CORE_BUILDS.size():
				if hud.garage_core_rect(ci).has_point(event.position):
					select_core_build(ci)
					return
			for i in UPGRADES.size():
				if hud.garage_card_rect(i).has_point(event.position):
					buy_upgrade(i)
					return
	if key in [KEY_ESCAPE, KEY_Z, KEY_ENTER]:
		garage_drag = false
		sound.play("click", -15., 0.9)
		switch(Mode.PLAY)
		camera_step(0.0, true)
	elif key == KEY_C:
		var cat := garage_paint_catalog()
		var unlocked_ids: Array[int] = []
		for pi in cat.size():
			if bool(cat[pi].unlocked): unlocked_ids.append(pi)
		if not unlocked_ids.is_empty():
			var cur := 0
			for ui_i in unlocked_ids.size():
				if String(cat[unlocked_ids[ui_i]].name) == garage_paint_name:
					cur = (ui_i + 1) % unlocked_ids.size()
					break
			select_garage_paint(unlocked_ids[cur])
	elif key >= KEY_1 and key <= KEY_7:
		buy_upgrade(key - KEY_1)
	elif key >= KEY_F1 and key <= KEY_F4:
		select_core_build(key - KEY_F1)

func save():
	if party.active: return
	if progress.read_error!=OK: notify("原存档无法读取，已停止自动保存以保护原文件",6.)
	elif progress.save()!=OK: notify("存档未能写入，请检查磁盘空间和目录权限",6.)

func set_quality(fast: bool):
	performance_mode = fast
	sync_render_scale()
	world.set_detail(fast)

func preferences_path() -> String:
	return progress.path.get_basename()+"-settings.cfg"

func load_preferences():
	var fields := ["reduced_motion","muted","performance","sensitivity","runner","outfit","finish","difficulty","team_size"]
	preferences_error = Progress.load_config(preferences,preferences_path(),{"options":fields})
	settings_saved = preferences_error==OK
	if not settings_saved: return
	var motion: Variant = preferences.get_value("options","reduced_motion",false)
	var muted: Variant = preferences.get_value("options","muted",false)
	var fast: Variant = preferences.get_value("options","performance",false)
	var level: Variant = preferences.get_value("options","sensitivity",11)
	var runner: Variant = preferences.get_value("options","runner",0)
	var outfit: Variant = preferences.get_value("options","outfit",0)
	var finish: Variant = preferences.get_value("options","finish",0)
	var difficulty: Variant = preferences.get_value("options","difficulty",1)
	var team_size: Variant = preferences.get_value("options","team_size",3)
	if difficulty is int and difficulty>=0 and difficulty<Arena.LEVELS.size(): arena.difficulty = difficulty
	if team_size is int and team_size in Arena.SIZES: arena.team_size = team_size
	if runner is int and runner>=0 and runner<Avatar.RUNNERS.size(): hero.runner = runner
	if outfit is int and outfit>=0 and outfit<Avatar.OUTFITS.size(): hero.outfit = outfit
	if finish is int and finish>=0 and finish<Avatar.FINISHES.size(): hero.finish = finish
	if motion is bool: reduced_motion = motion
	if muted is bool: sound.muted = muted or DisplayServer.get_name()=="headless"
	if fast is bool: set_quality(fast)
	if level is int: sensitivity = clampi(level,4,24)/4000.

func remember(option: String, value: Variant):
	preferences.set_value("options",option,value)
	settings_saved = preferences_error==OK and Progress.save_config(preferences,preferences_path())==OK
	if not settings_saved: notify("设置未能保存，仅本次有效",4.)

func change_bots(size_option: bool):
	if size_option:
		arena.team_size = Arena.SIZES[(Arena.SIZES.find(arena.team_size)+1)%Arena.SIZES.size()]
		notify("小队对战  ·  "+arena.team_label(),1.8)
		remember("team_size",arena.team_size)
	else:
		arena.difficulty = (arena.difficulty+1)%Arena.LEVELS.size()
		notify("人机难度  ·  "+Arena.LEVELS[arena.difficulty],1.8)
		remember("difficulty",arena.difficulty)
	sound.play("click",-14.)
	hud.queue_redraw()

func cancel_actions():
	queued_dash = Vector2.ZERO
	fire = false
	aim = false
	duel.reset_action()
	jump_buffer = 0.

func release_controls():
	space_held = false
	keys.clear()
	party.edges = 0
	cancel_actions()

func switch(to: Mode):
	if mode!=to and notice_mode!=Mode.PLAY: notice_time = 0.
	if mode==Mode.MAP and to!=Mode.MAP: party.pending_travel = 0
	# Mouse capture can enqueue a large recenter event on the next frame.
	if mode!=Mode.PLAY and to==Mode.PLAY: look_ready_tick = Engine.get_physics_frames()+2
	if mode not in [Mode.PAUSE,Mode.MAP] and to not in [Mode.PAUSE,Mode.MAP]: keys.clear()
	if mode in [Mode.LOBBY,Mode.PARTY]: hud.address_drafts[mode] = hud.address.text
	mode = to
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF if to==Mode.PLAY else Node.PHYSICS_INTERPOLATION_MODE_INHERIT
	hud.address.visible = (mode==Mode.LOBBY and not duo.peer) or (mode==Mode.PARTY and not party.peer)
	if hud.address.visible:
		hud.address.max_length = 21 if mode==Mode.PARTY else 15
		hud.address.text = hud.address_drafts.get(mode,"")
		hud.address.placeholder_text = "房主或匹配服 IPv4[:端口]" if mode==Mode.PARTY else "房主的局域网 IPv4 地址"
		hud.position_address()
		hud.edit_address()
	cancel_actions()
	if party.active and mode!=Mode.PLAY: party.edges = Pilot.CANCEL
	if mode==Mode.PLAY and gliding and space_held: keys[KEY_SPACE] = true
	if not headless_test:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if mode==Mode.PLAY else Input.MOUSE_MODE_VISIBLE
	if mode!=Mode.PLAY: sound.silence()
	hud.queue_redraw()

func start():
	var from_title := mode == Mode.TITLE
	if from_title:
		intro_from_xf = camera.transform
		intro_from_fov = camera.fov
		if progress.checkpoint>=0: travel(progress.checkpoint)
		else: relocate(Island.START)
		for bot in duel.foes: bot.visible = bot.flat().distance_to(pos)<190.
		if not headless_test and progress.checkpoint < 0 and not reduced_motion:
			intro_blend = 1.0
	switch(Mode.PLAY)
	region_time = 3.9
	region = world.region(pos)
	sound.play("gong",-11.,1.12)

func clear_battle():
	duel.clear_shots()
	for bot in duel.foes+duel.allies: bot.queue_free()
	if fx: fx.clear()

func peer_online(id: int) -> bool:
	var transport := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if id<=0 or not transport or id not in multiplayer.get_peers(): return false
	var remote := transport.get_peer(id)
	return remote!=null and remote.get_state()==ENetPacketPeer.STATE_CONNECTED

func open_lobby(squad := false):
	if driving:
		notify("停稳下车后再进入大厅")
		return
	before_lobby = mode
	keys.clear()
	party.original_size = arena.team_size
	party.original_level = arena.difficulty
	switch(Mode.PARTY if squad else Mode.LOBBY)

func party_input(event: InputEvent):
	var key := KEY_NONE
	if event is InputEventKey and not event.echo and event.pressed:
		if event.ctrl_pressed or event.meta_pressed or event.alt_pressed: return
		key = event.keycode if event.keycode else event.physical_keycode
	elif event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		for index in HUD.PARTY_KEYS.size():
			if hud.party_rect(index).has_point(event.position): key = HUD.PARTY_KEYS[index]
	if key==KEY_ESCAPE:
		party.stop()
		switch(before_lobby)
	elif party.peer:
		if party.hosting and key in [KEY_ENTER,KEY_KP_ENTER]: party.begin()
		else: return
	elif key==KEY_F5:
		party.kind = (party.kind+1)%Party.RULES.size()
		party.message = ""
	elif key in [KEY_F2,KEY_F3] and party.kind!=Party.Field.Kind.WORLD:
		change_bots(key==KEY_F3)
		party.original_size = arena.team_size
		party.original_level = arena.difficulty
	elif key==KEY_H: party.host()
	elif key in [KEY_ENTER,KEY_KP_ENTER,KEY_F6]: party.join(hud.address.text,key==KEY_F6)
	else: return
	get_viewport().set_input_as_handled()

func lobby_input(event: InputEvent):
	var key := KEY_NONE
	if event is InputEventKey and not event.echo:
		key = event.keycode if event.keycode else event.physical_keycode
		if not event.pressed: return
		if event.ctrl_pressed or event.meta_pressed or event.alt_pressed: return
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		if hud.lobby_button(2).has_point(event.position): key = KEY_ESCAPE
		elif hud.lobby_button(0).has_point(event.position): key = KEY_H
		elif hud.lobby_button(1).has_point(event.position): key = KEY_ENTER
		elif hud.lobby_button(3).has_point(event.position): key = KEY_A
		elif hud.lobby_button(4).has_point(event.position): key = KEY_F2
		elif hud.lobby_button(5).has_point(event.position) and duo.hosting: key = KEY_F4
	if key==KEY_ESCAPE:
		duo.stop()
		switch(before_lobby)
	elif key==KEY_A: duo.start_bot()
	elif key==KEY_F2 and (not duo.peer or duo.hosting): change_bots(false)
	elif key==KEY_F4: duo.toggle_backup()
	elif key==KEY_H: duo.connect_room(true)
	elif key in [KEY_ENTER,KEY_KP_ENTER]: duo.connect_room(false,hud.address.text)
	else: return
	get_viewport().set_input_as_handled()

func pause_game(paused: bool):
	if duo.active: duo.set_paused(paused)
	else: switch(Mode.PAUSE if paused else Mode.PLAY)

func battle(id: Arena.Match):
	if driving:
		notify("停稳后按 E 下车，再进入机器人对战")
		return
	park_solo()
	arena.reset(id)
	world.set_hour(16.9)
	duel = Encounters.new()
	duel.prepare(self)
	relocate(duo.spawn_at(duo.leads()) if id==Arena.Match.DUO else Arena.START)
	pitch = -.045
	hero.equip(Avatar.ORBIT if id==Arena.Match.DUO else 3)
	hp = max_hp()
	recovery = 0.
	invulnerable = 1.5
	hide_ui = false
	notice_time = 0.
	region_time = 0.
	if id!=Arena.Match.DUO: arena.spawn_wave(self)
	resume_after_transfer()

func park_solo():
	if mode==Mode.TITLE: start()
	if exploration:
		clear_battle()
		return
	return_state = {"pos":pos,"altitude":altitude,"vertical":vertical,"grounded":grounded,"hp":hp,
		"stamina":stamina,"yaw":yaw,"pitch":pitch,"look":hero.rotation.y,"slot":hero.selected,"phase":hero.phase,
		"hour":world.hour,"hide_ui":hide_ui,"recovery":recovery,"clock":clock,"pin":pin,"progress":progress,
		"velocity":velocity,"swimming":swimming,"gliding":gliding,"exhausted":exhausted,
		"dodge":dodge,"dash_dir":dash_dir,"coyote":coyote,"dodge_cooldown":dodge_cooldown,"invulnerable":invulnerable}
	exploration = duel
	exploration.reset_action()
	exploration.show_effects(false)
	for bot in exploration.foes: bot.visible = false
	for shard in shards: shard.visible = false
	car.visible = false
	fx.clear()

func enter_party(roaming: bool):
	if party.dedicated:
		if not roaming: arena.reset(Arena.Match.TEAM,false)
		world.hour = 9.4 if roaming else 16.9
		duel = Encounters.new()
		duel.prepare(self)
		mode = Mode.PLAY
		return
	if not exploration: switch(before_lobby)
	park_solo()
	if roaming:
		if not return_state.has("beacons"):
			return_state.beacons = []
			for beacon in world.beacons:
				for child in beacon.get_children(): return_state.beacons.append(child.material_override)
		for beacon in world.beacons:
			for index in beacon.get_child_count(): beacon.get_child(index).material_override = world.art.paint(["e7b968","ff734c","ffab67"][index],[.36,2.3,1.7][index])
		progress = Progress.new()
		progress.path = return_state.progress.path
		pin = Vector2.INF
		next_goal()
	else: arena.reset(Arena.Match.TEAM)
	duel = Encounters.new()
	duel.prepare(self)
	world.set_hour(9.4 if roaming else 16.9)
	hp = Pilot.LIFE
	hide_ui = false
	region_time = 0.
	notice_time = 0.
	switch(Mode.PLAY)

func resume_after_transfer():
	# A frame can render between the transfer input and the next physics tick.
	place_hero(world.footing(pos,BODY_RADIUS))
	hero.animate(1./Engine.physics_ticks_per_second,velocity.length(),not grounded,gliding,false,0.,0,dodge*4.,0.)
	camera_step(0.,true)
	switch(Mode.PLAY)

func leave_battle():
	if duo.active: duo.stop()
	if party.active: party.stop()
	clear_battle()
	arena.visible = false
	progress = return_state.progress
	sync_mods()
	pin = return_state.pin
	if return_state.has("beacons"):
		for beacon in world.beacons:
			for child in beacon.get_children(): child.material_override = return_state.beacons.pop_front()
	world.set_hour(return_state.hour)
	car.visible = true
	for i in shards.size(): shards[i].visible = i not in progress.shards
	relocate(return_state.pos)
	duel = exploration
	exploration = null
	duel.show_effects(true)
	altitude = return_state.altitude
	vertical = return_state.vertical
	grounded = return_state.grounded
	hp = return_state.hp
	stamina = return_state.stamina
	yaw = return_state.yaw
	pitch = return_state.pitch
	hero.rotation.y = return_state.look
	hero.phase = return_state.phase
	hero.equip(return_state.slot)
	hide_ui = return_state.hide_ui
	recovery = return_state.recovery
	clock = return_state.clock
	velocity = return_state.velocity
	swimming = return_state.swimming
	gliding = return_state.gliding and space_held
	exhausted = return_state.exhausted
	dodge = return_state.dodge
	dash_dir = return_state.dash_dir
	coyote = return_state.coyote
	dodge_cooldown = return_state.dodge_cooldown
	invulnerable = maxf(1.25,return_state.invulnerable)
	for bot in duel.foes: bot.visible = bot.flat().distance_to(pos)<190.
	next_goal()
	return_state.clear()
	resume_after_transfer()
	notify("已返回自由探索")

func unstuck():
	if arena.visible or unstuck_cooldown>0.: return
	if racing:
		reset_rally_car()
		unstuck_cooldown = 1.
		notify("已回到赛道  ·  计时继续",1.6)
		return
	if driving: return
	var destination := safe_spot(pos,.61,3.6)
	var facing := yaw
	if destination.is_finite():
		relocate(destination)
		yaw = facing
		camera_step(0.,true)
	else: travel(progress.checkpoint)
	unstuck_cooldown = 3.
	notify("已回到安全地面")

func _notification(what: int):
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and not headless_test:
		release_controls()
		preview_drag = false
		if mode==Mode.PLAY: pause_game(true)

func _input(event: InputEvent):
	if not is_node_ready(): return
	if event is InputEventKey and not event.pressed:
		var released: Key = event.physical_keycode if event.physical_keycode else event.keycode
		if released==KEY_SPACE: space_held = false
		keys.erase(released)
		return
	if party.dedicated or party.closing>0. or duo.closing>0.: return
	if duo.reconnecting>0. or party.reconnecting>0.:
		if event is InputEventKey and event.pressed and KEY_TAB in [event.keycode,event.physical_keycode]:
			if party.active: party.leave()
			else: leave_battle()
		return
	if mode==Mode.PARTY:
		party_input(event)
		return
	if mode==Mode.STUDIO:
		studio_input(event)
		return
	if mode==Mode.GARAGE:
		garage_input(event)
		return
	if mode==Mode.LOBBY:
		lobby_input(event)
		return
	var respawning := party.active and party.field.local.hp<=0.
	if event is InputEventMouseMotion and mode==Mode.PLAY:
		if Engine.get_physics_frames()<look_ready_tick: return
		var look_delta: Vector2 = event.screen_relative*sensitivity*(.61 if aim else 1.)
		if look_delta.is_zero_approx(): return
		if photo_mode:
			photo_yaw = wrapf(photo_yaw - look_delta.x, -PI, PI)
			photo_pitch = clampf(photo_pitch - look_delta.y, -1.35, 1.35)
			return
		yaw = wrapf(yaw-look_delta.x,-PI,PI)
		pitch = clampf(pitch-look_delta.y,-1.16,.71)
		look_tick = Engine.get_physics_frames()
		mouse_idle = 0.
		if not hide_ui: hud.markers.queue_redraw()
	elif event is InputEventMouseButton:
		if mode==Mode.MAP and event.pressed:
			if event.button_index==MOUSE_BUTTON_LEFT: hud.pick(event.position)
			elif event.button_index==MOUSE_BUTTON_RIGHT: pin = Vector2.INF
			return
		if mode!=Mode.PLAY:
			if event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
				if mode==Mode.PAUSE:
					if _pause_click(event.position): return
				if mode==Mode.TITLE:
					if hud.royale_rect().has_point(event.position):
						royale.start(self)
						return
					if hud.map_selector_rect().has_point(event.position):
						change_map(world.map_id + 1)
						return
					if hud.online_rect().has_point(event.position):
						open_lobby(true)
						return
					if hud.studio_rect().has_point(event.position):
						open_studio()
						return
					if hud.duo_rect().has_point(event.position):
						open_lobby()
						return
					if hud.runner_rect().has_point(event.position):
						change_runner()
						return
					for index in 2:
						if hud.bot_rect(index).has_point(event.position):
							change_bots(index==1)
							return
					for i in Arena.KEYS.size():
						if hud.battle_rect(i).has_point(event.position):
							battle(i)
							return
				confirm()
			return
		if respawning: return
		if photo_mode:
			if event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
				photo_fov = maxf(24.0, photo_fov - 4.0)
			elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				photo_fov = minf(85.0, photo_fov + 4.0)
			return
		if event.button_index==MOUSE_BUTTON_LEFT:
			if driving and event.pressed and horn_cd <= 0.0:
				horn_cd = 0.48
				sound.play("horn", -9.0)
				fx.pulse(car.position - car.basis.z * 2.1 + Vector3.UP * 0.75, "ffdc86", 2.8, -car.basis.z)
				if world.life and not arena.visible:
					world.life.disturb(car.position, 38.0, "horn", fx, sound)
				if events: events.accept_street_race()
				return
			fire = event.pressed
			if party.active: party.edges |= Pilot.PRESS if fire else Pilot.RELEASE
			if fire: duel.pressed = true
			else: duel.released = true
		if event.button_index==MOUSE_BUTTON_RIGHT: aim = event.pressed and not driving
		if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_UP]:
			equip(posmod(hero.selected+(1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1),Avatar.NAMES.size()))
	elif event is InputEventKey and not event.echo:
		var key: Key = event.physical_keycode if event.physical_keycode else event.keycode
		if key==KEY_SPACE and not respawning: space_held = true
		if mode==Mode.TITLE and key==KEY_P:
			change_runner()
			return
		if mode==Mode.TITLE and key==KEY_T:
			change_map(world.map_id + 1)
			return
		if mode==Mode.TITLE and key==KEY_R:
			royale.start(self)
			return
		if mode==Mode.TITLE and key==KEY_Y:
			open_studio()
			return
		if key in [KEY_O,KEY_I] and not party.active and not arena.visible and not (royale and royale.active) and mode in [Mode.TITLE,Mode.PLAY]:
			open_lobby(key==KEY_I)
			return
		if key in [KEY_F2,KEY_F3] and not arena.visible and not party.active and not (royale and royale.active) and mode in [Mode.TITLE,Mode.PLAY]:
			change_bots(key==KEY_F3)
			return
		if key==KEY_F11:
			var full := DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_FULLSCREEN
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
			return
		if key==KEY_N:
			sound.muted = not sound.muted
			sound.silence()
			notify("声音已关闭" if sound.muted else "声音已开启")
			remember("muted",sound.muted)
			return
		if key==KEY_K:
			reduced_motion = not reduced_motion
			shake = 0.
			if reduced_motion: fx.clear_wake()
			notify("镜头动效  ·  "+("减弱" if reduced_motion else "标准"),1.8)
			remember("reduced_motion",reduced_motion)
			return
		if key in [KEY_EQUAL,KEY_MINUS]:
			sensitivity = clampf(sensitivity+(.00025 if key==KEY_EQUAL else -.00025),.001,.006)
			notify("视角灵敏度  %d" % roundi(sensitivity*4000.))
			remember("sensitivity",roundi(sensitivity*4000.))
			return
		if key==KEY_L:
			set_quality(not performance_mode)
			notify("流畅模式" if performance_mode else "清晰模式",1.8)
			remember("performance",performance_mode)
			return
		if party.active:
			if key==KEY_TAB or (key==KEY_ESCAPE and mode in [Mode.WIN,Mode.DOWN]):
				party.leave()
				return
			if respawning and mode==Mode.PLAY and key not in [KEY_ESCAPE,KEY_F1,KEY_M,KEY_H]: return
			if mode==Mode.PLAY:
				if key==KEY_SPACE: party.edges |= Pilot.JUMP
				if key==KEY_Q:
					party.edges |= Pilot.DASH
					party.dash_input = dash_direction()
				if key==KEY_F: party.edges |= Pilot.WIND
				if key==KEY_E and party.field.roaming: party.command(-1)
				if key in Encounters.ORDER_KEYS and not party.field.roaming: party.command(Encounters.ORDER_KEYS.find(key))
			if key in [KEY_Q,KEY_F,KEY_E,KEY_R,KEY_V,KEY_C,KEY_T,KEY_U] or key in Arena.KEYS: return
			if key==KEY_M and not party.field.roaming: return
		elif royale and royale.active:
			if key==KEY_TAB or (mode in [Mode.DOWN,Mode.WIN] and key==KEY_ESCAPE):
				royale.leave()
				return
			if key in [KEY_R,KEY_Z] or key in Arena.KEYS: return
		elif arena.visible:
			if key==KEY_F4 and duo.hosting and mode in [Mode.PLAY,Mode.PAUSE]:
				duo.toggle_backup()
				return
			if key==KEY_TAB or (mode in [Mode.DOWN,Mode.WIN] and key==KEY_ESCAPE):
				if duo.active: duo.leave()
				else: leave_battle()
				return
			if mode==Mode.PLAY and arena.match_id==Arena.Match.TEAM and key in Encounters.ORDER_KEYS:
				duel.command(Encounters.ORDER_KEYS.find(key))
				return
			if key in [KEY_M,KEY_E,KEY_R,KEY_V,KEY_C,KEY_T,KEY_U]: return
		elif mode in [Mode.TITLE,Mode.PLAY,Mode.PAUSE] and key in Arena.KEYS:
			battle(Arena.KEYS.find(key))
			return
		if mode==Mode.TITLE and key in [KEY_W,KEY_A,KEY_S,KEY_D]: start()
		if mode!=Mode.PLAY:
			if key in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]: confirm()
			elif key==KEY_ESCAPE and mode==Mode.TITLE: get_tree().quit()
			elif key in [KEY_ESCAPE,KEY_M,KEY_F1] and mode in [Mode.MAP,Mode.PAUSE]: pause_game(false)
			elif mode==Mode.MAP and key==KEY_HOME: travel(-1)
			elif mode==Mode.PAUSE and key in [KEY_1, KEY_2, KEY_3]:
				pause_tab = key - KEY_1
				sound.play("click", -14., 1.1)
				hud.queue_redraw()
			elif mode==Mode.PAUSE and key==KEY_X: get_tree().quit()
			return
		if photo_mode:
			if key in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_Q, KEY_E, KEY_SHIFT]:
				keys[key] = true
				return
			match key:
				KEY_P, KEY_ESCAPE: toggle_photo_mode()
				KEY_H: photo_ui = not photo_ui
				KEY_F:
					photo_filter = (photo_filter + 1) % PHOTO_FILTERS.size()
					_apply_photo_filter()
					sound.play("orb", -15., 1.2)
				KEY_T:
					world.set_hour(world.hour + 3.0)
					sound.play("orb", -16., 1.05)
				KEY_F5:
					var nw: int = (world.weather + 1) % Island.WEATHER_NAMES.size()
					world.set_weather(nw)
					sound.play("orb", -15., 1.1)
				KEY_SPACE: capture_photo()
			return
		if key in [KEY_W,KEY_A,KEY_S,KEY_D,KEY_SHIFT,KEY_SPACE,KEY_C] or (driving and key==KEY_Q): keys[key] = true
		match key:
			KEY_ESCAPE,KEY_F1: pause_game(true)
			KEY_M: switch(Mode.MAP)
			KEY_P:
				if not arena.visible and not party.active and not (royale and royale.active):
					toggle_photo_mode()
			KEY_H: hide_ui = not hide_ui
			KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6,KEY_7,KEY_8: equip(key-KEY_1)
			KEY_SPACE: jump_buffer = Motor.JUMP_BUFFER
			KEY_Q: dash()
			KEY_U: unstuck()
			KEY_F:
				if driving:
					if racing: notify("计时赛中仅限地面竞速")
					else:
						var flying := car.toggle_aero(world)
						fx.pulse(car.position+Vector3.UP*.8,"64fbff",7.5)
						sound.play("orb" if flying else "dash",-10.,1.25 if flying else .85)
						notify("展翼飞行  ·  空格上升  /  Q 下降  /  F 收翼" if flying else "已切回陆地巡航",2.6)
				else: duel.wind_break()
			KEY_E: interact()
			KEY_V: call_car()
			KEY_R: rally()
			KEY_X:
				if royale and royale.active and not driving:
					royale.use_medkit()
				elif driving and world.story and not arena.visible and not party.active:
					world.story.cycle_radio(sound)
			KEY_Z:
				if not arena.visible and not party.active:
					open_garage()
			KEY_C:
				if royale and royale.active and not driving and not swimming:
					royale.throw_grenade(keys.has(KEY_SHIFT))
				elif not swimming or driving:
					car.repaint()
			KEY_F5:
				if not arena.visible and not party.active:
					var next_w: int = (world.weather+1)%Island.WEATHER_NAMES.size()
					world.set_weather(next_w)
					if next_w==Island.Weather.AURORA and world.light_level>.35: world.set_hour(21.4)
					elif next_w==Island.Weather.RAINBOW and world.light_level<.55: world.set_hour(16.2)
					elif next_w==Island.Weather.MIST and (world.hour<5.4 or world.hour>10.2): world.set_hour(6.35)
					sound.play("orb",-14.,1.1)
					notify("天象流转  ·  "+Island.WEATHER_NAMES[next_w],2.4)
			KEY_T:
				world.set_hour(world.hour+4.)
				notify("时光流转  ·  %02d:%02d" % [floori(world.hour),int(fmod(world.hour,1.)*60.)])

func confirm():
	if royale and royale.active and mode in [Mode.DOWN,Mode.WIN]:
		royale.start(self)
		return
	if party.active and mode in [Mode.DOWN,Mode.WIN]:
		if party.hosting: party.begin()
		return
	if arena.visible and mode in [Mode.DOWN,Mode.WIN]:
		if duo.active: duo.rematch()
		else: battle(arena.match_id)
		return
	match mode:
		Mode.TITLE: start()
		Mode.DOWN:
			hp = max_hp()
			travel(progress.checkpoint)
			invulnerable = 4.
		Mode.PAUSE: pause_game(false)
		Mode.WIN,Mode.MAP: switch(Mode.PLAY)

func _pause_click(p: Vector2) -> bool:
	for ti in 3:
		if hud.pause_tab_rect(ti).has_point(p):
			pause_tab = ti
			sound.play("click", -14., 1.1)
			hud.queue_redraw()
			return true
	if hud.pause_resume_rect().has_point(p):
		pause_game(false)
		return true
	if pause_tab == 1:
		# Interactive commercial settings controls: BGM/SFX volume steppers, Quality, Sensitivity, Motion, Fullscreen
		if hud.setting_btn_rect(0, 0).has_point(p):
			sound.bgm_volume = maxf(0.0, sound.bgm_volume - 0.15)
			sound.play("click", -14., 0.95)
			hud.queue_redraw(); return true
		if hud.setting_btn_rect(0, 1).has_point(p):
			sound.bgm_volume = minf(1.0, sound.bgm_volume + 0.15)
			sound.play("click", -14., 1.12)
			hud.queue_redraw(); return true
		if hud.setting_btn_rect(1, 0).has_point(p):
			sound.sfx_volume = maxf(0.0, sound.sfx_volume - 0.15)
			sound.play("click", -14., 0.95)
			hud.queue_redraw(); return true
		if hud.setting_btn_rect(1, 1).has_point(p):
			sound.sfx_volume = minf(1.0, sound.sfx_volume + 0.15)
			sound.play("click", -14., 1.12)
			hud.queue_redraw(); return true
		if hud.setting_btn_rect(2, 0).has_point(p):
			sensitivity = maxf(0.001, sensitivity - 0.00025)
			remember("sensitivity", roundi(sensitivity * 4000.)); sound.play("click", -14., 0.95)
			hud.queue_redraw(); return true
		if hud.setting_btn_rect(2, 1).has_point(p):
			sensitivity = minf(0.006, sensitivity + 0.00025)
			remember("sensitivity", roundi(sensitivity * 4000.)); sound.play("click", -14., 1.12)
			hud.queue_redraw(); return true
		if hud.setting_toggle_rect(3).has_point(p):
			set_quality(not performance_mode)
			remember("performance", performance_mode); sound.play("click", -14., 1.08)
			hud.queue_redraw(); return true
		if hud.setting_toggle_rect(4).has_point(p):
			reduced_motion = not reduced_motion
			remember("reduced_motion", reduced_motion); sound.play("click", -14., 1.08)
			hud.queue_redraw(); return true
		if hud.setting_toggle_rect(5).has_point(p):
			sound.muted = not sound.muted
			if sound.muted: sound.silence()
			remember("muted", sound.muted); hud.queue_redraw(); return true
		if hud.setting_toggle_rect(6).has_point(p):
			var fs := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if fs else DisplayServer.WINDOW_MODE_FULLSCREEN)
			hud.queue_redraw(); return true
	return false

func toggle_photo_mode():
	photo_mode = not photo_mode
	keys.clear()
	if photo_mode:
		_saved_cam_xf = camera.global_transform
		_saved_cam_fov = camera.fov
		photo_pos = camera.global_position
		var eul := camera.global_basis.get_euler()
		photo_pitch = clampf(eul.x, -1.35, 1.35)
		photo_yaw = eul.y
		photo_fov = clampf(camera.fov, 24.0, 85.0)
		photo_ui = true
		photo_flash = 0.0
		_apply_photo_filter()
		sound.play("orb", -12., 1.32)
	else:
		photo_filter = 0
		_apply_photo_filter()
		camera.global_transform = _saved_cam_xf
		camera.fov = _saved_cam_fov
		sound.play("orb", -14., 0.88)

func _apply_photo_filter():
	if not world or not world.env: return
	var e: Environment = world.env
	e.adjustment_enabled = true
	if photo_filter == 0:
		e.adjustment_brightness = 1.01; e.adjustment_contrast = 1.06; e.adjustment_saturation = 1.10
	elif photo_filter == 1: # 日系青橙胶片
		e.adjustment_brightness = 1.06; e.adjustment_contrast = 1.14; e.adjustment_saturation = 1.24
	elif photo_filter == 2: # 赛博霓虹暗调
		e.adjustment_brightness = 0.90; e.adjustment_contrast = 1.26; e.adjustment_saturation = 1.34
	else: # 黑金电影大片
		e.adjustment_brightness = 0.95; e.adjustment_contrast = 1.28; e.adjustment_saturation = 0.42

func capture_photo():
	photo_flash = 1.0
	sound.play("casing", -8., 1.65)
	var prev_ui := photo_ui
	photo_ui = false
	hud.queue_redraw()
	await RenderingServer.frame_post_draw
	var stamp := Time.get_datetime_string_from_system().replace(":", "-")
	var path := "user://skywake_photo_%s.png" % stamp
	get_viewport().get_texture().get_image().save_png(path)
	photo_ui = prev_ui
	stunt_toast = "摄影大片已保存 · " + path.get_file()
	stunt_toast_time = 2.6
	stunt_toast_col = Color("ffdc86")

func _tick_photo_mode(dt: float):
	photo_flash = maxf(0.0, photo_flash - dt * 3.8)
	var basis_p := Basis.from_euler(Vector3(photo_pitch, photo_yaw, 0.0))
	var spd := 22.0 if keys.has(KEY_SHIFT) else 10.5
	var move := Vector3.ZERO
	move += -basis_p.z * axis(KEY_S, KEY_W)
	move += basis_p.x * axis(KEY_A, KEY_D)
	move += Vector3.UP * axis(KEY_Q, KEY_E)
	if move.length_squared() > 0.001:
		photo_pos += move.normalized() * spd * dt
		var min_y := maxf(Island.SEA + 0.5, world.height(Vector2(photo_pos.x, photo_pos.z)) + 0.45)
		photo_pos.y = maxf(min_y, photo_pos.y)
	camera.global_position = photo_pos
	camera.global_basis = basis_p
	camera.fov = lerpf(camera.fov, photo_fov, 1.0 - exp(-dt * 12.0))
	hud.queue_redraw()

func equip(id: int):
	if driving or id==hero.selected: return
	if party.active: party.edges &= ~(Pilot.PRESS|Pilot.RELEASE)
	duel.reset_action()
	duel.cooldown = minf(.14,duel.cooldown)
	hero.equip(id)
	hero.set_tier2(royale.has_tier2(id) if (royale and royale.active) else progress.has_weapon_tier2(id))
	sound.play("click",-16.,1.+.094*id)

func axis(negative: Key, positive: Key) -> float:
	return float(keys.has(positive))-float(keys.has(negative))

func input_axes() -> Vector2:
	return Vector2(axis(KEY_A,KEY_D),axis(KEY_W,KEY_S)).normalized()

func wish() -> Vector2:
	return input_axes().rotated(-yaw)

func dash_direction() -> Vector2:
	var direction := wish()
	return Vector2.UP.rotated(-yaw) if direction.is_zero_approx() else direction

func dash():
	if driving or swimming or dodge_cooldown>DASH_BUFFER or stamina<DASH_COST: return
	var direction := dash_direction()
	if dodge_cooldown>0.:
		queued_dash = direction
		return
	begin_dash(direction)

func begin_dash(direction: Vector2):
	dash_dir = direction
	dodge = .242
	dodge_cooldown = DASH_COOLDOWN
	invulnerable = maxf(invulnerable,.342)
	stamina -= DASH_COST
	duel.reset_action()
	fx.pulse(focus(),"59f8ff",2.8,Vector3(dash_dir.x,0.,dash_dir.y))
	sound.play("dash",-12.)
	# Proactive Perfect Dodge detection: dashing right as an enemy attack winds up or bolt nears!
	if evade_cooldown <= 0. and not duo.active and not party.active:
		var threat := false
		for foe in duel.foes:
			if foe.hp <= 0. or not foe.visible: continue
			if foe.windup > 0. and foe.windup <= 0.36:
				var d := pos.distance_to(foe.flat())
				if (foe.kind == 0 and d < 5.6) or (foe.kind == 2 and d < 8.5) or (foe.kind == 1 and d < 26.):
					threat = true
					break
		if not threat:
			var me := focus()
			for p in duel.projectiles:
				if not p.friendly and p.node.position.distance_to(me) < 4.6:
					threat = true
					break
		if threat:
			trigger_perfect_dodge()

func trigger_perfect_dodge():
	if evade_cooldown > 0.: return
	evade_cooldown = 1.05
	stamina = minf(100., stamina + 35.)
	exhausted = false
	duel.wind = minf(100., duel.wind + 20.)
	if not duo.active and not party.active:
		bullet_time = 0.75
		counter_ready = 2.6
	freeze = maxf(freeze, .038)
	shake = maxf(shake, .09)
	fx.perfect_evade(hero.position, Vector3(dash_dir.x, 0., dash_dir.y))
	sound.play("evade", -7.5)
	if not arena.visible and not party.active:
		award_credits(15, "极限闪避 · 时空裂隙  /  下次攻击 ×2.2", true, Color("6cf8ff"))
	else:
		stunt_toast = "极限闪避 · 时空裂隙  /  下次攻击 ×2.2"
		stunt_toast_time = 2.1
		stunt_toast_col = Color("6cf8ff")

func hurt(amount: float, incoming := Vector2.ZERO):
	if mode!=Mode.PLAY: return
	# Logical Perfect Dodge («极限闪避»): dodging right through an enemy attack triggers Bullet-Time & Counter!
	if dodge>0.02 and not driving:
		trigger_perfect_dodge()
		return
	if duel.ward_remaining(hero.position)>0.:
		fx.pulse(focus(),"73ffbd",2.6,Vector3(-incoming.x,.2,-incoming.y).normalized() if incoming.length_squared()>.01 else Vector3.UP)
		sound.play("bell",-16.,1.35)
		return
	if invulnerable>0.: return
	if royale and royale.active and driving and not royale.car_wrecked:
		royale.damage_vehicle(amount * 1.45)
		invulnerable = .35
		return
	var eff := amount*(.4 if driving else 1.)
	# Resonance Core Build 3 (苍穹铁壁): 25% damage mitigation + automatic shockwave knockback below 45% HP!
	if progress.core_build == 3 and not driving:
		eff *= 0.75
		if hp - eff < max_hp() * 0.45 and aegis_cd <= 0.0:
			aegis_cd = 12.0
			core_proc_flash = 1.35
			fx.pulse(hero.position + Vector3.UP * 1.1, "c88aff", 12.0)
			sound.play_3d("poise", hero.position, -6.0, 0.82, 120.0)
			for f in duel.foes:
				if f.hp > 0.0 and f.flat().distance_to(pos) < 12.5:
					f.hit(18.0, pos.direction_to(f.flat()) * 2.2, 42.0)
			notify("苍穹铁壁触发 · 抗击退脉冲波!", 1.8)
	if incoming.length_squared() > 0.001:
		damage_arcs.append({"dir": incoming.normalized(), "t": 1.35})
		if damage_arcs.size() > 6: damage_arcs.pop_front()
	if royale and royale.active: eff = royale.absorb_damage(eff)
	hp = maxf(0.,hp-eff)
	invulnerable = .71
	recovery = 6.
	red_edge = .7
	hit_from = incoming.normalized()
	shake = .21
	if not driving:
		hero.flinch()
		fx.burst_dir(focus(),Vector3(-hit_from.x,.25,-hit_from.y),"ff5e48",10,.85)
	sound.play("hit",-8.,.63)
	if hp<=0.:
		if royale and royale.active: royale.on_player_down()
		else: switch(Mode.DOWN)

func damage_bearing() -> Vector2:
	return hit_from.rotated(yaw) if red_edge>0. else Vector2.ZERO

func safe_spot(center: Vector2, radius: float, offset: float) -> Vector2:
	for i in 36:
		var p := center+Vector2.from_angle(i*2.4)*(offset+floorf(i/8.)*1.83)
		if not world.blocked(p,world.height(p),radius) and world.height(p)>Island.SEA and world.slope(p).y>.81: return p
	return Vector2.INF

func call_car():
	if driving or boating or racing: return
	if swimming:
		if boat and not arena.visible and not party.active:
			boat.visible = true
			boat.dock(world, pos + Vector2.UP.rotated(-yaw) * 4.8, yaw)
			fx.pulse(boat.position + Vector3.UP * 0.25, "6ef8ff", 7.0, Vector3.UP)
			sound.play("splash", -10., 0.92)
			notify("苍穹快艇已就位  ·  按 E 登艇启航")
		return
	var on_deck := world.deck_height(pos, altitude) > -1e5
	if on_deck:
		car.park(world, pos + Vector2.UP.rotated(-yaw) * 4.2, yaw, altitude + 2.0)
		fx.pulse(car.position + Vector3.UP * .43, "55ecff", 6.)
		sound.play("orb", -14., .71)
		notify("赤隼已就位  ·  按 E 上车")
		return
	var parking := safe_spot(pos,1.84,4.2)
	if not parking.is_finite():
		notify("附近没有平坦的停车位置")
		return
	car.park(world,parking,yaw)
	if royale and royale.active: royale.reset_vehicle_hp()
	fx.pulse(car.position+Vector3.UP*.43,"55ecff",6.)
	sound.play("orb",-14.,.71)
	notify("赤隼已就位  ·  按 E 上车")

func can_light() -> int:
	for i in Island.SITES.size():
		if i in progress.lit or (i==5 and progress.lit.size()<5): continue
		if pos.distance_to(Island.SITES[i])<9. and duel.remaining(i)==0: return i
	return -1

func interact():
	if boating:
		if absf(boat.speed) > 9.0:
			notify("松开油门减速后再离艇")
			return
		boating = false
		boat.set_pilot(false)
		boat.speed = 0.0
		var spot := safe_spot(boat.flat(), 0.4, 3.6)
		if spot.is_finite():
			relocate(spot)
		else:
			pos = boat.flat() + Vector2.RIGHT.rotated(-boat.yaw) * 3.4
			altitude = Island.SEA - 0.65
			swimming = true
			grounded = false
			hero.visible = true
			hero.position = Vector3(pos.x, altitude, pos.y)
		yaw = boat.yaw
		camera_step(0., true)
		sound.play("splash", -12., 1.05)
		return
	if driving:
		if car.aero_mode:
			notify("请先按 F 收起飞翼并降落后下车")
			return
		if absf(car.speed)>7.:
			notify("按住空格刹车，停稳后下车")
			return
		var spot := safe_spot(pos,.37,2.9)
		var on_deck := world.deck_height(pos, car.position.y) > -1e5
		if on_deck:
			var side_p := pos + Vector2.RIGHT.rotated(-car.yaw) * 2.5
			car.park(world, pos, car.yaw, car.position.y)
			car.set_driver(false)
			relocate(side_p)
			altitude = maxf(world.footing(side_p, BODY_RADIUS), world.deck_height(side_p, car.position.y + 1.5))
			hero.position = Vector3(pos.x, altitude, pos.y)
			yaw = car.yaw
			camera_step(0., true)
			return
		if spot.is_finite():
			car.park(world,pos,car.yaw,car.position.y)
			car.set_driver(false)
			relocate(spot)
			yaw = car.yaw
			camera_step(0.,true)
		else: notify("车门被挡住了，换个地方停车")
		return
	if royale and royale.active:
		if royale.interact_loot(): return
		if car.position.distance_to(hero.position)<9.5:
			driving = true
			notice_time = 0.
			queued_dash = Vector2.ZERO
			hero.visible = false
			car.set_driver(true, hero.runner, hero.outfit)
			shadow.visible = false
			gliding = false
			swimming = false
			fire = false
			aim = false
			duel.reset_action()
			yaw = car.yaw
			pitch = -.212
			pos = car.flat()
			altitude = car.position.y
			velocity = Vector2.ZERO
			camera_step(0.,true)
			sound.play("buzz",-12.,.78)
		elif boat and boat.visible and boat.position.distance_to(hero.position) < 10.5:
			_board_boat()
		else: notify("按 V 召唤跑车/快艇 · 靠近补给箱自动拾取")
		return
	var id := can_light()
	if id>=0:
		progress.lit.append(id)
		progress.checkpoint = id
		hp = max_hp()
		hero.trigger_interact()
		mark_lit(id)
		if progress.lit.size()==5: duel.boss()
		next_goal()
		pin = Vector2.INF
		fx.interact_ripple(hero.position+Vector3.UP*1.1,"6bfffa")
		fx.burst(world.point(Island.SITES[id],4.),"5dfff0",57,2.5)
		fx.pulse(world.point(Island.SITES[id],.63),"5dfff0",26.)
		sound.play("gong",-7.)
		award_credits(150, "风塔共鸣奖励", true, Color("6ef8ff"))
		notify(Island.NAMES[id]+" 已点亮  ·  传送点已解锁",4.)
		if world.story and not arena.visible and not party.active:
			world.story.on_tower_lit(progress.lit.size(), Island.NAMES[id])
		save()
		if id==5: switch(Mode.WIN)
	elif car.position.distance_to(hero.position)<9.5:
		driving = true
		notice_time = 0.
		queued_dash = Vector2.ZERO
		hero.visible = false
		car.set_driver(true, hero.runner, hero.outfit)
		shadow.visible = false
		gliding = false
		swimming = false
		fire = false
		aim = false
		duel.reset_action()
		yaw = car.yaw
		pitch = -.212
		pos = car.flat()
		altitude = car.position.y
		velocity = Vector2.ZERO
		camera_step(0.,true)
		sound.play("buzz",-12.,.78)
	elif boat and boat.visible and boat.position.distance_to(hero.position) < 10.5 and not arena.visible and not party.active:
		_board_boat()
	elif not arena.visible and not party.active:
		if world.story:
			var t_idx: int = world.story.nearest_terminal(hero.position, 5.8)
			if t_idx >= 0:
				var res: Dictionary = world.story.trigger_terminal(t_idx)
				var tpos: Vector3 = res.pos
				var to_t := Vector2(tpos.x - pos.x, tpos.z - pos.y)
				if to_t.length_squared() > 0.04: hero.rotation.y = atan2(-to_t.x, -to_t.y)
				hero.trigger_interact()
				hp = max_hp()
				stamina = 100.
				exhausted = false
				duel.wind = minf(100., duel.wind + 35.)
				fx.interact_ripple(tpos + Vector3.UP * 1.4, "5ef4eb")
				fx.pulse(tpos + Vector3.UP * 0.4, "ffdc86", 4.5)
				sound.play("orb", -10., 1.12)
				if res.get("first", false):
					award_credits(120, "黑匣子解密奖金", true, Color("ffdc86"))
				return
			var sn_idx: int = world.story.nearest_story_npc(hero.position, 6.2)
			if sn_idx >= 0:
				var sn_data: Dictionary = world.story.story_npcs[sn_idx]
				var sres: Dictionary = world.story.talk_story_npc(sn_idx)
				var sn_pos: Vector3 = sres.pos
				var to_sn := Vector2(sn_pos.x - pos.x, sn_pos.z - pos.y)
				if to_sn.length_squared() > 0.04: hero.rotation.y = atan2(-to_sn.x, -to_sn.y)
				hero.trigger_interact()
				fx.interact_ripple(sn_pos + Vector3.UP * 1.1, "7effef")
				sound.play("harp", -14., 1.08)
				if sn_data.get("city_race", false) and events:
					events.start_city_circuit()
				elif sn_data.get("barista_buff", false):
					hp = max_hp()
					stamina = 100.
					exhausted = false
					car.juice = 100.
					city_buff_timer = 60.0
					stunt_toast = "「都市特调」生效 · 60s 疾风奔跑与滑翔加速!"
					stunt_toast_time = 2.6
					stunt_toast_col = Color("ffdc86")
				return
			var tcar: Dictionary = world.story.nearest_traffic_car(hero.position, 5.4)
			if tcar.get("ok", false):
				var cres: Dictionary = world.story.commandeer_traffic_car(tcar, sound)
				if not cres.is_empty():
					var cp: Vector3 = cres.pos
					car.park(world, Vector2(cp.x, cp.z), float(cres.yaw), cp.y)
					car.apply_custom_paint(String(cres.paint))
					car.juice = 100.
					driving = true
					notice_time = 0.
					queued_dash = Vector2.ZERO
					hero.visible = false
					car.set_driver(true, hero.runner, hero.outfit)
					shadow.visible = false
					gliding = false
					swimming = false
					fire = false
					aim = false
					duel.reset_action()
					yaw = car.yaw
					pitch = -.212
					pos = car.flat()
					altitude = car.position.y
					velocity = Vector2.ZERO
					camera_step(0., true)
					fx.pulse(car.position + Vector3.UP * 0.6, "ffdc74", 8.0)
					sound.speak_text("喂！！那是我的车！！", -2.5)
					if world.life: world.life.disturb(car.position, 20.0, "horn", fx, sound)
					stunt_toast = "路人司机：喂！！那是我的车！！ · 已征用「%s」并同步车漆!" % String(cres.label)
					stunt_toast_time = 3.2
					stunt_toast_col = Color("ffdc86")
					return
		if world.ecology:
			var npc_idx: int = world.ecology.nearest_npc(hero.position, 6.5)
			if npc_idx >= 0:
				var npc_pos: Vector3 = world.ecology.npcs[npc_idx].pos
				var to_npc := Vector2(npc_pos.x - pos.x, npc_pos.z - pos.y)
				if to_npc.length_squared() > 0.04:
					hero.rotation.y = atan2(-to_npc.x, -to_npc.y)
				hero.trigger_interact()
				fx.interact_ripple(npc_pos + Vector3.UP * 1.1, "7effef")
				sound.play("harp", -14., 1.08)
				var eco_msg: String = world.ecology.talk_to_npc(npc_idx)
				notify(eco_msg, 4.6)
				var colon := eco_msg.find("：")
				var spoken := eco_msg.substr(colon + 1) if colon >= 0 else eco_msg
				sound.speak_text(spoken, -3.0)
				return
		if world.story:
			var c_idx: int = world.story.nearest_cafe(hero.position, 6.8)
			if c_idx >= 0:
				hp = max_hp()
				stamina = 100.
				exhausted = false
				car.juice = 100.
				city_buff_timer = 60.0
				hero.trigger_interact()
				fx.interact_ripple(hero.position + Vector3.UP * 0.9, "ffcf7a")
				sound.play("upgrade", -11., 1.14)
				world.story.say("咖啡师", String(world.story.cafes[c_idx].name), "ffcf7a", "刚冲好的「都市特调海盐拿铁」！生命、体力与氮气全满，并附带 60 秒疾风加速！", 4.6)
				stunt_toast = "「都市特调」生效 · 60s 疾风奔跑与滑翔加速!"
				stunt_toast_time = 2.6
				stunt_toast_col = Color("ffdc86")
				return
			var v_idx: int = world.story.nearest_vending(hero.position, 4.4)
			if v_idx >= 0:
				var vpos: Vector3 = world.story.vending_kiosks[v_idx].pos
				hp = max_hp()
				stamina = 100.
				exhausted = false
				car.juice = 100.
				city_buff_timer = 60.0
				hero.trigger_interact()
				fx.interact_ripple(vpos + Vector3.UP * 1.0, "64f8ff")
				sound.play("orb", -10., 1.18)
				stunt_toast = "%s · 能量饮补满状态 + 60s 疾风加速!" % String(world.story.vending_kiosks[v_idx].name)
				stunt_toast_time = 2.6
				stunt_toast_col = Color("6ef8ff")
				return
		if world.life:
			var cit_idx: int = world.life.nearest_citizen(hero.position, 4.8)
			if cit_idx >= 0:
				var cres: Dictionary = world.life.talk_to_citizen(cit_idx, hero.position)
				var cpos: Vector3 = cres.pos
				var to_c := Vector2(cpos.x - pos.x, cpos.z - pos.y)
				if to_c.length_squared() > 0.04: hero.rotation.y = atan2(-to_c.x, -to_c.y)
				hero.trigger_interact()
				fx.interact_ripple(cpos + Vector3.UP * 1.1, "84ffeb")
				sound.play("harp", -14., 1.16)
				if world.story:
					world.story.say("市民 · " + String(cres.name), "风屿居民", "84ffeb", String(cres.text), 5.0)
				if bool(cres.get("first_tip", false)):
					award_credits(20, "热心市民小费 · %s" % String(cres.name), true, Color("84ffeb"))
				return
		if world.ecology:
			var fire_pos: Vector3 = world.ecology.nearest_campfire(hero.position, 5.2)
			if fire_pos.is_finite():
				hp = max_hp()
				stamina = 100.
				exhausted = false
				hero.trigger_interact()
				fx.interact_ripple(fire_pos + Vector3.UP * 0.35, "ffb448")
				sound.play("orb", -13., 0.88)
				notify("篝火歇息  ·  生命与体力已完全恢复", 3.0)
				return
		notify("按 V 在身边召唤跑车")
	else: notify("按 V 在身边召唤跑车")

func _board_boat():
	boating = true
	driving = false
	notice_time = 0.
	queued_dash = Vector2.ZERO
	hero.visible = false
	boat.set_pilot(true, hero.runner, hero.outfit)
	shadow.visible = false
	gliding = false
	swimming = false
	fire = false
	aim = false
	duel.reset_action()
	yaw = boat.yaw
	pitch = -.20
	pos = boat.flat()
	altitude = boat.position.y
	velocity = Vector2.ZERO
	camera_step(0., true)
	sound.play("splash", -10., 0.88)

func world_interact_hint() -> String:
	if driving or boating or arena.visible or party.active: return ""
	if boat and boat.visible and boat.position.distance_to(hero.position) < 10.5:
		return "E    驾驶苍穹快艇"
	if world.story:
		var sh: String = world.story.interact_hint(hero.position)
		if not sh.is_empty(): return sh
		var tc: Dictionary = world.story.nearest_traffic_car(hero.position, 5.4)
		if tc.get("ok", false):
			return "E    征用「%s」· 立即驾驶并同步车漆" % String(tc.label)
	if world.ecology:
		var npc_idx: int = world.ecology.nearest_npc(hero.position, 6.5)
		if npc_idx >= 0: return "E    与 %s 交谈" % String(world.ecology.npcs[npc_idx].title)
		if world.ecology.nearest_campfire(hero.position, 5.2).is_finite(): return "E    篝火歇息  ·  恢复生命与体力"
	if world.life:
		var cit_idx: int = world.life.nearest_citizen(hero.position, 4.8)
		if cit_idx >= 0: return "E    与市民「%s」搭话" % String(world.life.citizens[cit_idx].name)
	return ""

func mark_lit(id: int):
	var b := world.beacons[id]
	for child in b.get_children():
		if child.name == "SkyBeam":
			var bm := child.material_override as ShaderMaterial
			if bm: bm.set_shader_parameter("beam_col", Vector3(0.28, 0.96, 1.0))
		else:
			child.material_override = world.art.paint("61ffed",1.48)

func update_navigation():
	if pin.is_finite() and pos.distance_to(pin)<6.: pin = Vector2.INF
	if Engine.get_physics_frames()%30==0: next_goal()

func next_goal():
	goal = -1
	var dist := INF
	for i in Island.SITES.size():
		if i in progress.lit or (i==5 and progress.lit.size()<5): continue
		var distance := pos.distance_to(Island.SITES[i])
		if distance<dist:
			goal = i
			dist = distance

func target() -> Vector2:
	if royale and royale.active:
		for ad in royale.airdrops:
			if not ad.entry.opened: return Vector2(ad.entry.pos.x, ad.entry.pos.z)
		if pos.distance_to(royale.next_center) > royale.next_radius: return royale.next_center
		return Vector2.INF
	if duo.active and is_instance_valid(duo.trial): return duo.trial.destination()
	if arena.visible: return Vector2.INF
	if racing: return world.gates[gate]
	if pin.is_finite(): return pin
	return Island.SITES[goal] if goal>=0 else Vector2.INF

func make_shards():
	var crystal_mesh: Mesh = world.art.load_glb_mesh("wind_crystal", preload("res://assets/props/wind_crystal.glb"), false)
	for i in 24:
		var p := world.track.sample_baked((i+.38)*world.track.get_baked_length()/24.)
		var n := world.art.node(self,world.point(p,1.34))
		var mi := MeshInstance3D.new()
		mi.mesh = crystal_mesh
		mi.scale = Vector3.ONE * 1.42
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(mi)
		n.visible = i not in progress.shards
		shards.append(n)

func collect(dt: float):
	for i in shards.size():
		var n := shards[i]
		if not n.visible: continue
		var dist := n.position.distance_to(focus())
		if dist<85.: n.rotation.y += dt*1.98
		if dist<(3.6 if driving else 2.12):
			n.visible = false
			progress.shards.append(i)
			hp = minf(max_hp(),hp+14.)
			car.juice = 100.
			fx.burst(n.position,"6bfffa",21)
			sound.play("orb",-11.)
			award_credits(40, "", false)
			notify("拾取风晶  %02d / 24    ·    攻击提升 / +40 币" % progress.shards.size())
			save()
	# Floating Sky Island Relics (+120 Wind Island Credits + Full Restore!)
	var hero_p := car.position if driving else hero.position
	for sr in world.sky_relics:
		if sr.collected: continue
		if hero_p.distance_to(sr.pos) < (5.5 if driving else 4.2):
			sr.collected = true
			var rn: Node3D = sr.node
			rn.visible = false
			hp = max_hp()
			stamina = 100.
			car.juice = 100.
			fx.burst(sr.pos, "ffdc86", 34, 1.8)
			fx.pulse(sr.pos, "6ef8ff", 12.)
			sound.play("upgrade", -8.)
			award_credits(120, "苍穹遗物 · %s" % String(sr.name), true, Color("ffdc86"))
			save()

func relocate(p: Vector2):
	exit_boat_force()
	fx.clear_wake()
	pos = p
	var floor_y := world.footing(pos,BODY_RADIUS)
	altitude = maxf(floor_y,Island.SEA)
	vertical = 0.
	velocity = Vector2.ZERO
	hero.reset_pose()
	dodge_cooldown = 0.
	queued_dash = Vector2.ZERO
	if mode in [Mode.PAUSE,Mode.MAP]: keys.clear()
	exhausted = false
	grounded = altitude<=floor_y+.01
	var nr := world.region(pos)
	if nr != region:
		region = nr
		region_time = 2.6
	jump_buffer = 0.
	coyote = 0.
	aim = false
	fire = false
	freeze = 0.
	bullet_time = 0.
	counter_ready = 0.
	shake = 0.
	red_edge = 0.
	hit_from = Vector2.ZERO
	driving = false
	if car: car.set_driver(false)
	gliding = false
	swimming = false
	stamina = 100.
	dodge = 0.
	stop_rally()
	hero.position = Vector3(pos.x,altitude,pos.y)
	hero.visible = true
	hero.rotation.y = 0.
	yaw = 0.
	pitch = -.131
	shadow.visible = hero.visible
	shadow.position = world.point(pos,.14)
	duel.clear_shots()
	camera_step(0.,true)

func travel(id: int):
	if id!=-1 and id not in progress.lit: return
	if party.active and party.field.roaming and exploration:
		if party.field.local.recovery>0. or party.field.local.hp<=0.: return
		party.request_travel(id+1)
		return
	var dst: Vector2 = Island.START if id<0 else Island.SITES[id]+Vector2(0.,5.)
	relocate(dst)
	pin = Vector2.INF
	region = ""
	invulnerable = 2.
	if car.flat().distance_to(pos)>12.: call_car()
	next_goal()
	switch(Mode.PLAY)
	fx.pulse(focus(),"7effef",5.)
	sound.play("orb",-9.)

func rally():
	if racing:
		stop_rally()
		notify("已退出环岛挑战")
		return
	if not driving:
		notify("先按 V 召唤跑车，按 E 上车后再按 R 参赛")
		return
	car.juice = 100.
	gate = 0
	lap_time = 0.
	unstuck_cooldown = 0.
	racing = true
	reset_rally_car()
	show_gate()
	sound.play("gong",-11.)
	notice_time = 0.

func reset_rally_car():
	var offset := gate*world.track.get_baked_length()/world.gates.size()
	pos = world.track.sample_baked(offset)
	var tangent := world.track.sample_baked(offset+2.)-pos
	yaw = atan2(-tangent.x,-tangent.y)
	pitch = -.203
	car.park(world,pos,yaw)
	altitude = car.position.y
	away_time = 0.
	shake = 0.
	camera_step(0.,true)

func show_gate():
	away_time = 0.
	var length := world.track.get_baked_length()
	var spacing := length/world.gates.size()
	race_route.clear()
	for sample in (21 if gate==world.gates.size()-1 else 31):
		race_route.append(world.track.sample_baked((gate+sample/20.)*spacing))
	checkpoint_ring.visible = racing
	var p := world.gates[gate]
	var ahead := world.track.sample_baked(fposmod((gate+1)*spacing+2.,length))
	var dir := p.direction_to(ahead)
	checkpoint_ring.position = world.point(p)
	checkpoint_ring.rotation.y = atan2(dir.x,dir.y)

func stop_rally():
	racing = false
	away_time = 0.
	race_route.clear()
	checkpoint_ring.visible = false

func wrong_way() -> bool:
	return racing and away_time>=.65

func clock_text(seconds: float) -> String:
	var hundredths := roundi(seconds*100.)
	var whole := floori(hundredths/100.)
	return "%02d:%02d.%02d" % [floori(whole/60.),whole%60,hundredths%100]

func space_down() -> bool:
	return keys.has(KEY_SPACE) or (not headless_test and mode == Mode.PLAY and Input.is_physical_key_pressed(KEY_SPACE))

func ride(dt: float):
	var was_air := car.airborne
	var prev_air_t := car.air_time
	var previous := car.flat()
	var crash := car.drive(dt,axis(KEY_S,KEY_W),axis(KEY_A,KEY_D),space_down(),keys.has(KEY_SHIFT),world,keys.has(KEY_Q))
	pos = car.flat()
	altitude = car.position.y
	_bump_cd = maxf(0., _bump_cd - dt)
	if city_buff_timer > 0.: city_buff_timer = maxf(0., city_buff_timer - dt)
	# Solid anti-clipping collision for Cafés, Diners, Kiosks, Fountain, Billboards, ALL Traffic Vehicles & Citizens!
	if not arena.visible and not party.active and not car.aero_mode:
		if world.story:
			var pcol: Dictionary = world.story.resolve_prop_collision(pos, altitude, 1.58)
			if bool(pcol.hit):
				var np: Vector2 = pcol.pos
				pos = np
				car.position.x = np.x
				car.position.z = np.y
				var hit_spd := absf(car.speed)
				if hit_spd > 4.5: crash = maxf(crash, hit_spd * 0.72)
				car.speed = -signf(car.speed) * minf(4.5, hit_spd * 0.28)
			var tcol: Dictionary = world.story.resolve_traffic_collision(pos, altitude, 1.05, true)
			if bool(tcol.hit):
				var tp: Vector2 = tcol.pos
				pos = tp
				car.position.x = tp.x
				car.position.z = tp.y
				var hit_spd := absf(car.speed)
				if hit_spd > 5.0: crash = maxf(crash, hit_spd * 0.85)
				car.speed = -signf(car.speed) * minf(6.0, hit_spd * 0.34)
				if _bump_cd <= 0.0:
					_bump_cd = 0.48
					shake = maxf(shake, clampf(hit_spd * 0.012, 0.08, 0.28))
					fx.burst((car.position + Vector3(tcol.car_pos)) * 0.5 + Vector3.UP * 0.8, "ffcf64", 16, 1.3)
					sound.play("break", -11., randf_range(0.86, 1.12))
					sound.play("horn", -12., randf_range(0.82, 1.06))
					var dbub: String = String(tcol.get("bubble", ""))
					if not dbub.is_empty(): sound.speak_text(dbub, -3.0)
					if world.life: world.life.disturb(car.position, 22.0, "horn", fx, sound)
		if world.life:
			world.life.resolve_citizen_collision(pos, altitude, 1.68, true)
	# Stunt Jump Ramp Detection & 40m Parabolic Launch Bonus!
	if not car.aero_mode and not car.airborne and absf(car.speed) >= 18.0 and world.ecology and not arena.visible:
		for rm in world.ecology.stunt_ramps:
			if float(rm.cd) > 0.0: continue
			if pos.distance_to(Vector2(rm.xz)) < 6.4:
				rm.cd = 5.5
				car.launch_stunt(float(rm.up), 12.5)
				car.juice = minf(100., car.juice + 32.)
				fx.pulse(car.position + Vector3.UP * 0.6, "ffbe48", 9.5)
				fx.burst(car.position, "6ef8ff", 18, 1.45)
				sound.play("backfire", -8., 1.15)
				sound.play("dash", -8., 0.85)
				stunt_toast = "%s · 腾空飞跃!!" % String(rm.name)
				stunt_toast_time = 2.0
				stunt_toast_col = Color("ffdc86")
				break
	if was_air and not car.airborne and prev_air_t >= 0.65:
		shake = maxf(shake, 0.14)
		fx.pulse(car.position + Vector3.UP * 0.25, "ffcf58", 8.5, Vector3.UP)
		sound.play("hit", -11., 0.72)
		award_credits(80, "飞跃大峡谷 %.1fs" % prev_air_t, true, Color("ffdc86"))
	if crash>6.:
		shake = minf(.37,.014*crash)
		fx.burst(focus(),"ffbc5a",13,1.41)
		sound.play("break",-13.)
	# Twin-diffuser supercar turbo backfire on nitro ignition!
	if car.boosting and not car.was_boosting:
		for side: float in [-1., 1.]:
			var nozzle := car.position + car.basis.z * 2.18 + car.basis.x * (0.60 * side) + Vector3.UP * 0.34
			fx.backfire_flash(nozzle, car.basis.z, true)
		sound.play("backfire", -10., randf_range(0.95, 1.12))
	# Continuous surface-aware tire ruts & spray (mud/grass/sand/snow tracks whenever rolling, dark rubber on asphalt drift/brake!)
	var surf := world.surface_kind(pos, altitude)
	var road_n := world.deck_normal(pos, altitude) if world.deck_height(pos, altitude) > world.height(pos) - 0.5 else world.slope(pos)
	var abs_spd := absf(car.speed)
	if not car.aero_mode and abs_spd > 3.5:
		var leave_rut := (surf >= 1 and surf <= 3) or (car.drifting and abs_spd > 11.) or (car.braking and abs_spd > 16.)
		if leave_rut and Engine.get_physics_frames() % 2 == 0:
			var back_vel := car.basis.z * (2.6 + abs_spd * 0.08)
			for side: float in [-1., 1.]:
				var wheel_p := car.position + car.basis.z * 1.52 + car.basis.x * (0.84 * side)
				var w_xz := Vector2(wheel_p.x, wheel_p.z)
				var w_y := maxf(world.height(w_xz), world.deck_height(w_xz, altitude + 1.0))
				fx.skid_mark(Vector3(wheel_p.x, w_y, wheel_p.z), -car.basis.z, road_n, surf, 1.18 if surf >= 1 else 1.0)
				if car.drifting or (surf >= 1 and abs_spd > 9.5 and Engine.get_physics_frames() % 4 == 0):
					if surf == 0: fx.tire_smoke(wheel_p + Vector3.UP * 0.16, back_vel, car.drift_time > 1.4)
					else: fx.surface_spray(wheel_p + Vector3.UP * 0.16, back_vel, surf)
		if world.life and not arena.visible:
			world.life.hit_props_with_mover(car.position, -car.basis.z * car.speed, 2.35, fx, sound)
	if car.drifting and abs_spd > 12.:
		car.drift_time += dt
		if Engine.get_physics_frames() % 4 == 0:
			fx.burst(car.position + car.basis.z * 1.81, "ffda85", 3, .53)
	elif car.drift_time > 0.:
		if car.drift_time >= 0.72 and not car.aero_mode:
			var d_credits := clampi(roundi(car.drift_time * 18.), 15, 75)
			car.juice = minf(100., car.juice + 22.)
			sound.play("orb", -12., 1.24)
			award_credits(d_credits, "完美漂移 %.1fs  ·  +22%% 氮气" % car.drift_time, true, Color("ffdc86"))
		car.drift_time = 0.
	# Forza-style Highway Speed-Trap Gates ("环海测速门")!
	if world.story != null and not arena.visible and not party.active:
		for trap in world.story.speed_traps:
			if float(trap.cd) > 0.: trap.cd = maxf(0., float(trap.cd) - dt)
			elif absf(car.speed) >= 22.2 and pos.distance_to(trap.xz) < 8.4:
				trap.cd = 8.0
				var kmh := roundi(absf(car.speed) * 3.6)
				var stars := 3 if kmh >= 185 else (2 if kmh >= 140 else 1)
				var star_str: String = ["★", "★★", "★★★"][stars - 1]
				var reward: int = [40, 75, 120][stars - 1]
				var tid: int = int(trap.id)
				var new_rec := tid >= 0 and tid < progress.speed_best.size() and kmh > progress.speed_best[tid]
				if new_rec: progress.speed_best[tid] = kmh
				car.juice = minf(100., car.juice + 35.)
				fx.pulse(car.position + Vector3.UP * 1.1, "ffe278" if stars >= 2 else "6ef8ff", 9.0)
				sound.play("upgrade" if stars == 3 or new_rec else "nearmiss", -8.5)
				var rec_tag := "  ·  新纪录!" if new_rec else ""
				award_credits(reward, "测速 %d KM/H %s · %s%s" % [kmh, star_str, String(trap.name), rec_tag], true, Color("ffdc86") if stars >= 2 else Color("6ef8ff"))
				if new_rec: save()
	# Highway Near-Miss Turbo Boost ("极限擦车") against civilian coastal traffic!
	for k in near_miss_cd.keys():
		near_miss_cd[k] = float(near_miss_cd[k]) - dt
		if float(near_miss_cd[k]) <= 0.: near_miss_cd.erase(k)
	if not car.aero_mode and absf(car.speed) >= 20.0 and world.story != null and not arena.visible and not party.active:
		for ci in world.story.highway_cars.size():
			if near_miss_cd.has(ci): continue
			var hcar: Node3D = world.story.highway_cars[ci].node
			var h_xz := Vector2(hcar.position.x, hcar.position.z)
			if pos.distance_to(h_xz) < 4.25 and absf(altitude - hcar.position.y) < 3.0:
				near_miss_cd[ci] = 3.6
				car.juice = minf(100., car.juice + 26.)
				shake = maxf(shake, 0.055)
				fx.pulse(car.position + Vector3.UP * 0.72, "6ef8ff", 4.8, -car.basis.z)
				sound.play("nearmiss", -8.5)
				award_credits(20, "极限擦车  ·  +26% 氮气", true, Color("6ef8ff"))
				break
	if racing:
		lap_time += dt
		var to_gate := world.gates[gate]-pos
		var approach := (pos-previous).dot(to_gate.normalized())/dt
		if approach< -3.: away_time += dt
		elif approach>1.: away_time = 0.
		else: away_time = maxf(0.,away_time-dt)
		if to_gate.length()<8.1:
			fx.pulse(focus(),"82fff6",9.5)
			sound.play("orb",-12.)
			car.juice = minf(100.,car.juice+9.)
			gate += 1
			if gate>=world.gates.size():
				stop_rally()
				var record := progress.best<=0. or lap_time<progress.best
				if record: progress.best = lap_time
				var result := "刷新个人最佳" if record else "个人最佳  "+clock_text(progress.best)
				award_credits(200, "环岛赛完赛奖金", true, Color("ffdc86"))
				notify("环岛完赛  "+clock_text(lap_time)+"    ·    "+result,6.)
				save()
			else: show_gate()

func steer_boat(dt: float):
	boat.sail(dt, axis(KEY_S, KEY_W), axis(KEY_A, KEY_D), keys.has(KEY_SHIFT), world, fx)
	pos = boat.flat()
	altitude = boat.position.y

func place_hero(land: float):
	hero.position = Vector3(pos.x,altitude,pos.y)
	hero.motion = velocity
	hero.rise = vertical
	hero.aim_pitch = pitch
	hero.swimming = swimming
	var normal := Vector3.UP if land>world.height(pos)+.04 else world.slope(pos)
	var right := Vector3.FORWARD.cross(normal).normalized()
	shadow.basis = Basis(right,normal,right.cross(normal)).scaled_local(Vector3(1.28,1.,1.1))
	shadow.position = Vector3(pos.x,land+.058,pos.y)
	shadow.visible = not swimming and altitude-land<4.

func walk(dt: float):
	var input := wish()
	var running := keys.has(KEY_SHIFT) and not exhausted and not aim and input.length_squared()>.1
	dodge_cooldown = maxf(0.,dodge_cooldown-dt)
	if swimming or stamina<DASH_COST: queued_dash = Vector2.ZERO
	if dodge_cooldown<=0. and queued_dash!=Vector2.ZERO:
		begin_dash(queued_dash)
		queued_dash = Vector2.ZERO
	dodge = maxf(0.,dodge-dt)
	if Motor.try_jump(self,dt):
		sound.play("leap",-16.)
		fx.pulse(hero.position+Vector3.UP*.17,"d2ffda",1.53)
	if dodge>0. and Engine.get_physics_frames()%3==0: fx.burst(focus(),"58fff1",3,.48)
	var impact := vertical-Motor.GRAVITY*dt if not grounded else 0.
	var dive_axis := -1. if (swimming and keys.has(KEY_C)) else 0.
	var sp_held := space_down()
	var land := Motor.advance(self,world,dt,input,running,sp_held,dive_axis)
	if city_buff_timer > 0.:
		city_buff_timer = maxf(0., city_buff_timer - dt)
		stamina = minf(100., stamina + dt * 14.)
		if not input.is_zero_approx() and not swimming:
			var extra := input * (2.6 if gliding else (2.2 if running else 1.4)) * dt
			pos = world.slide(pos, extra, altitude + 0.55, BODY_RADIUS)
	# Solid anti-clipping collision on foot for Cafés, Kiosks, Fountain, Traffic Vehicles (climbable roofs!) & Citizens!
	if not arena.visible and not party.active:
		var extra_roof := -INF
		if world.story:
			var pcol: Dictionary = world.story.resolve_prop_collision(pos, altitude, BODY_RADIUS)
			if bool(pcol.hit): pos = pcol.pos
			extra_roof = maxf(extra_roof, float(pcol.roof_y))
			var tcol: Dictionary = world.story.resolve_traffic_collision(pos, altitude, BODY_RADIUS + 0.14, false)
			if bool(tcol.hit): pos = tcol.pos
			extra_roof = maxf(extra_roof, float(tcol.roof_y))
		if world.life:
			pos = world.life.resolve_citizen_collision(pos, altitude, BODY_RADIUS, false)
		if extra_roof > land and altitude <= extra_roof + 0.35 and vertical <= 0.0:
			land = extra_roof
			altitude = extra_roof
			vertical = 0.0
			grounded = true
			gliding = false
	if not arena.visible:
		var sky_up := world.sky_updraft(Vector3(pos.x, altitude, pos.y))
		if sky_up > 0.05 and (gliding or not grounded or sp_held):
			grounded = false
			gliding = true
			stamina = minf(100., stamina + dt * 32.)
			vertical = lerpf(vertical, 26.0 * sky_up, minf(1., dt * 5.2))
			if Engine.get_physics_frames() % 6 == 0: fx.burst(Vector3(pos.x, altitude + .4, pos.y), "76f7ff", 3, .65)
		elif gliding and world.ecology:
			var updraft: float = world.ecology.waterfall_updraft(Vector3(pos.x,altitude,pos.y))
			if updraft>.05:
				vertical = lerpf(vertical,11.5*updraft,minf(1.,dt*4.5))
				if Engine.get_physics_frames()%8==0: fx.burst(Vector3(pos.x,altitude+.4,pos.y),"8cf4ff",2,.55)
			var sand_tw: Vector2 = world.ecology.sandstorm_tailwind()
			if sand_tw.length_squared() > 0.25:
				velocity = (velocity + sand_tw * dt).limit_length(24.0)
				if Engine.get_physics_frames() % 6 == 0:
					fx.burst(Vector3(pos.x, altitude + 0.5, pos.y), "ffbe58", 2, 0.55)
	if grounded and impact< -6. and jump_buffer<=0.:
		hero.landing = minf(1.,-impact/13.)
		fx.burst(Vector3(pos.x,altitude+.18,pos.y),"fbd989",8,.47)
		sound.play("step",-11.)
		shake = .047
	place_hero(land)
	if duel.attack>.31 and hero.selected in [0,2]:
		hero.rotation.y = lerp_angle(hero.rotation.y,duel.facing,1.-exp(-dt*26.))
	elif aim or (duel.attack>0. and (hero.selected==1 or hero.selected>=3)):
		hero.rotation.y = lerp_angle(hero.rotation.y,yaw,1.-exp(-dt*23.))
	elif velocity.length_squared()>.16 and duel.attack<.66:
		hero.rotation.y = lerp_angle(hero.rotation.y,atan2(-velocity.x,-velocity.y),1.-exp(-dt*19.))
	if grounded and velocity.length()>2.2:
		footstep -= dt
		if footstep<=0.:
			sound.play("step",-21.,randf_range(.89,1.22))
			footstep = .24 if running else .35
			left_foot = not left_foot
			if swimming: fx.pulse(Vector3(pos.x,Island.SEA+.08,pos.y),"cfecff",2.1)
			else:
				var fsurf := world.surface_kind(pos, altitude)
				if fsurf in [2, 3] or (fsurf == 1 and world.weather == Island.Weather.STORM):
					fx.footprint(Vector3(pos.x, altitude, pos.y), hero.rotation.y, world.slope(pos), fsurf, left_foot)
					if running: fx.surface_spray(Vector3(pos.x, altitude + 0.10, pos.y), Vector3(-velocity.x * 0.25, 0.85, -velocity.y * 0.25), fsurf)
	if world.life and not arena.visible and velocity.length() > 4.5:
		world.life.hit_props_with_mover(hero.position, Vector3(velocity.x, 0., velocity.y), 0.72, fx, sound)

func camera_blocked(eye: Vector3) -> bool:
	var flat := Vector2(eye.x,eye.z)
	var min_y := world.height(flat)+.35 if (swimming and altitude<Island.SEA-1.05) else maxf(Island.SEA,world.height(flat))+.24
	return eye.y<min_y or world.blocked(flat,eye.y-.12,CAMERA_RADIUS)

func camera_clearance(anchor: Vector3, axis_dir: Vector3, reach: float) -> float:
	if arena.visible:
		if axis_dir.y<0.: reach = minf(reach,maxf(0.,(anchor.y-Arena.FLOOR-.24)/-axis_dir.y))
		var end := anchor+axis_dir*reach
		for box in camera_boxes:
			var contact = box.intersects_segment(anchor,end)
			if contact!=null: reach = minf(reach,maxf(0.,anchor.distance_to(contact)-.002))
		return reach
	var clear := 0.
	while clear<reach:
		var probe := minf(reach,clear+.22)
		if camera_blocked(anchor+axis_dir*probe):
			for iteration in 5:
				var middle := (probe+clear)*.5
				if camera_blocked(anchor+axis_dir*middle): probe = middle
				else: clear = middle
			return clear
		clear = probe
	return reach

func _process(_dt: float):
	if mode!=Mode.PLAY or not camera or not is_physics_processing(): return
	var weight := Engine.get_physics_interpolation_fraction() if view_tick==Engine.get_physics_frames() and get_tree().physics_interpolation else 1.
	present_view(weight)

func present_view(weight: float):
	var pose := view_from.interpolate_with(view_to,weight)
	if look_tick>=view_tick-1:
		var rotation_now := Basis.from_euler(Vector3(pitch,yaw,0.))
		var pivot := pivot_from.lerp(pivot_to,weight)
		var arm_from := view_from.basis.transposed()*(view_from.origin-pivot_from)
		var arm_to := view_to.basis.transposed()*(view_to.origin-pivot_to)
		var arm := arm_from.lerp(arm_to,weight)
		var offset := rotation_now*Vector3(arm.x,arm.y,0.)
		if not offset.is_zero_approx():
			var axis := offset.normalized()
			pivot += axis*camera_clearance(pivot,axis,offset.length())
		var clearance := camera_clearance(pivot,rotation_now.z,arm.z)
		pose.origin = pivot+rotation_now.z*clearance
		if not driving and not boating and clearance<=.91: hero.visible = false
		pose.basis = rotation_now*Basis(Vector3.BACK,pose.basis.get_euler().z)
	camera.transform = pose
	camera.fov = lerpf(zoom_from,zoom_to,weight)

func kick_camera_recoil(amount: float):
	if reduced_motion: return
	recoil_pitch = minf(0.14, recoil_pitch + amount)

func camera_step(dt: float, snap := false):
	var blend := 1. if snap else 1.-exp(-dt*14.4)
	mouse_idle += dt
	var in_veh := driving or boating
	var veh_yaw := car.yaw if driving else (boat.yaw if boating else yaw)
	var veh_spd := absf(car.speed) if driving else (absf(boat.speed) if boating else 0.0)
	if in_veh and mouse_idle>.84 and veh_spd>2.:
		var follow := smoothstep(.84,1.21,mouse_idle)*smoothstep(2.,6.,veh_spd)
		var recenter := wrapf(veh_yaw-yaw,-PI,PI)*(1.-exp(-dt*5.93*follow))
		yaw = wrapf(yaw+clampf(recenter,-4.6*dt,4.6*dt),-PI,PI)
		if driving:
			var forward := -car.basis.z
			var target_pitch := -.206+asin(clampf(forward.y,-.52,.51))*.76
			pitch = lerpf(pitch,target_pitch,1.-exp(-dt*5.*follow))
		else:
			pitch = lerpf(pitch, -0.20, 1.-exp(-dt*5.*follow))
	var shoulder := .78 if not in_veh else 0.
	var distance := 4.05
	var fov := 55.
	if boating:
		distance = 10.6 if reduced_motion else 10.2 + absf(boat.speed) * 0.045
		fov = 65. if reduced_motion else 62. + absf(boat.speed) * 0.16 + (5.5 if boat.boosting else 0.)
	elif driving:
		distance = (9.4 if car.aero_mode else 8.4) if reduced_motion else (8.8 if car.aero_mode else 7.8)+absf(car.speed)*.019
		fov = 65. if reduced_motion else (64. if car.aero_mode else 61.)+absf(car.speed)*.144+(6.5 if car.boosting else 0.)
	elif aim:
		distance = 2.46
		shoulder = .90
		fov = 33. if hero.selected==5 else 44.
	elif gliding:
		distance = 6.1
		fov = 69.
	elif duel.tempest>0.:
		distance = 7.28
		fov = 74.
	elif duel.danger and hero.selected in [0,2]:
		distance = 5.43
		shoulder = 1.14
		fov = 65.
	elif not reduced_motion: fov += clampf(velocity.length()-.7,0.,13.)*.53
	if bullet_time > 0. and not reduced_motion:
		fov -= 4.8 * clampf(bullet_time / 0.35, 0., 1.)
	if boss_intro_timer > 0.0 and not reduced_motion:
		var bi_w := sin(clampf(boss_intro_timer / 2.6, 0., 1.) * PI)
		fov -= 6.5 * bi_w
	if reduced_motion and not driving and not aim: fov = 55.
	var rot := Basis.from_euler(Vector3(pitch,yaw,0.))
	var height := altitude+(2.28 if driving else (1.58 if aim else 1.65))
	var height_blend := blend if grounded and not driving else 1.-exp(-dt*20.)
	follow_height = height if snap else clampf(lerpf(follow_height,height,height_blend),height-.35,height+.42)
	var anchor := Vector3(pos.x,follow_height,pos.y)
	pivot_from = anchor if snap else pivot_to
	pivot_to = anchor
	shoulder_offset = camera_clearance(anchor,rot.x,lerpf(shoulder_offset,shoulder,blend))
	anchor += rot.x*shoulder_offset
	var reach := lerpf(boom,distance,blend)
	if not snap: reach = minf(reach,boom+dt*(18. if driving else 9.))
	boom = camera_clearance(anchor,rot.z,reach)
	camera.position = anchor+rot.z*boom
	recoil_pitch = lerpf(recoil_pitch, 0.0, 1.0 - exp(-dt * 14.0))
	camera.rotation = Vector3(pitch + recoil_pitch, yaw, -car.slip*.083 if driving and not reduced_motion else 0.)
	zoom_from = fov if snap else zoom_to
	zoom_to = lerpf(zoom_from,fov,blend)
	camera.fov = zoom_to
	camera.far = 2200. if arena.visible else 9600.
	if reduced_motion: shake = 0.
	elif shake>.001:
		var shaken := camera.position+rot*Vector3(sin(clock*59.)*.72,cos(clock*77.)*.84,0.)*shake
		if not camera_blocked(shaken): camera.position = shaken
		shake *= exp(-16.*dt)
	view_tick = Engine.get_physics_frames()
	# Seamless one-take cinematic transition from Title dolly camera straight into live third-person gameplay!
	if intro_blend > 0.001 and not snap:
		intro_blend = maxf(0., intro_blend - dt * 1.15)
		var ease_t := intro_blend * intro_blend * (3. - 2. * intro_blend)
		camera.transform = camera.transform.interpolate_with(intro_from_xf, ease_t)
		camera.fov = lerpf(camera.fov, intro_from_fov, ease_t)
	view_from = camera.transform if snap else view_to
	view_to = camera.transform
	world.update_cover(Vector2(camera.position.x,camera.position.z))
	world.set_underwater(maxf(0.,Island.SEA-camera.position.y))
	if not driving and not boating: hero.visible = boom>(.91 if snap or hero.visible else 1.1)
	if snap:
		look_tick = -10
		camera.reset_physics_interpolation()
		hero.reset_physics_interpolation()
		car.reset_physics_interpolation()
		shadow.reset_physics_interpolation()

func _physics_process(dt: float):
	if party.dedicated:
		party.tick(dt)
		if party.active and party.field.result<0: world.tick(dt,false)
		return
	if warp_alpha > 0.0:
		warp_alpha = maxf(0.0, warp_alpha - dt * 1.15)
	if notice_mode!=Mode.PLAY and notice_time>0.:
		notice_time = maxf(0.,notice_time-dt)
		hud.queue_redraw()
	if duo.reconnecting>0. or duo.closing>0.:
		hud.queue_redraw()
		return
	if party.peer or party.active:
		var was_active := party.active
		party.tick(dt)
		if was_active and not party.active: return
		if party.active:
			if party.field.result>=0: return
			clock += dt
			world.tick(dt)
			fx.tick(dt,hero if gliding and not reduced_motion else null)
			red_edge = maxf(0.,red_edge-dt)
			if notice_mode==Mode.PLAY: notice_time = maxf(0.,notice_time-dt)
			if mode==Mode.PLAY: sound.tick(dt,velocity.length(),false,arena.visible)
			hud.queue_redraw()
			return
	if mode!=Mode.PLAY:
		if mode==Mode.STUDIO:
			if spirit: spirit.visible = false
			hero.rotation.y = preview_yaw
			hero.animate(dt,0.,false,false,true,0.,0,0.,0.)
			frame_studio(dt)
		elif mode==Mode.GARAGE:
			world.tick(dt * 0.25, true, car.position if car else hero.position)
			fx.tick(dt, null, world, sound)
			frame_garage(dt)
		elif mode==Mode.TITLE:
			world.tick(dt*.5)
			if world.story: world.story.tick(dt*.5, hero.position, 0., false, false, false, null)
			hero.animate(dt,0.,false,false,false,0.,0,0.,0.)
			frame_title(dt)
		hud.queue_redraw()
		return
	if photo_mode:
		_tick_photo_mode(dt)
		return
	if freeze>0.:
		freeze = maxf(0.,freeze-dt)
		return
	clock += dt
	var eye_pos := car.position if driving else (boat.position if boating else hero.position)
	world.tick(dt,true,eye_pos)
	if world.story and not (royale and royale.active):
		world.story.tick(dt, eye_pos, absf(car.speed) if driving else (absf(boat.speed) if boating else velocity.length()), driving, gliding, mode == Mode.PLAY and not arena.visible and not party.active, sound)
	if world.lightning_struck and not arena.visible:
		sound.play("thunder",-4.,.92)
		if world.life: world.life.disturb(eye_pos, 95.0, "blast", fx, sound)
	horn_cd = maxf(0., horn_cd - dt)
	invulnerable = maxf(0.,invulnerable-dt)
	evade_cooldown = maxf(0.,evade_cooldown-dt)
	bullet_time = maxf(0.,bullet_time-dt)
	counter_ready = maxf(0.,counter_ready-dt)
	overdrive_timer = maxf(0., overdrive_timer - dt)
	aegis_cd = maxf(0., aegis_cd - dt)
	core_proc_flash = maxf(0., core_proc_flash - dt)
	boss_intro_timer = maxf(0., boss_intro_timer - dt)
	ach_toast_timer = maxf(0., ach_toast_timer - dt)
	_check_achievements(dt)
	for dai in range(damage_arcs.size() - 1, -1, -1):
		damage_arcs[dai].t = float(damage_arcs[dai].t) - dt
		if float(damage_arcs[dai].t) <= 0.0: damage_arcs.remove_at(dai)
	if gliding or dodge > 0.02:
		if progress.core_build == 2 and overdrive_timer < 1.0: core_proc_flash = 1.1
		overdrive_timer = maxf(overdrive_timer, 4.0)
	if progress.core_build == 2 and overdrive_timer > 0.0 and duel.cooldown > 0.0:
		duel.cooldown = maxf(0.0, duel.cooldown - dt * 0.32)
	stunt_toast_time = maxf(0.,stunt_toast_time-dt)
	recovery = maxf(0.,recovery-dt)
	red_edge = maxf(0.,red_edge-dt)
	notice_time = maxf(0.,notice_time-dt)
	region_time = maxf(0.,region_time-dt)
	if driving: ride(dt)
	elif boating: steer_boat(dt)
	else: walk(dt)
	if boat:
		boat.visible = not arena.visible and not party.active
		if boat.visible and not boating: boat.idle_bob(dt)
	car.illumination(world.light_level)
	camera_step(dt)
	if royale and royale.active:
		royale.tick(dt)
		if mode != Mode.PLAY:
			sound.silence()
			return
	duel.tick(dt)
	if events: events.tick(dt)
	if mode!=Mode.PLAY:
		sound.silence()
		return
	if not driving and not boating: hero.animate(dt,hero.motion.length(),not grounded,gliding,aim,duel.attack,duel.combo,dodge*4.,duel.charge)
	tick_spirit(dt)
	if not arena.visible and not (royale and royale.active):
		collect(dt)
		if world.life:
			world.life.tick(dt, eye_pos, absf(car.speed) if driving else velocity.length(), driving, fx, sound)
		if not driving and world.ecology and notice_time<=0.:
			var whisper: String = world.ecology.check_npc_whisper(hero.position,dt)
			if not whisper.is_empty():
				sound.play("harp",-18.,1.05)
				notify(whisper,4.4)
	elif not arena.visible and world.life:
		world.life.tick(dt, eye_pos, absf(car.speed) if driving else velocity.length(), driving, fx, sound)
	# Real-time physical grass trampling & supercar/wind-break shockwave wake!
	var wake_r := 3.9 if driving else (7.8 if duel.tempest > 0.0 else 1.75)
	var wake_s := clampf(absf(car.speed) / 14.0, 0.65, 1.55) if driving else (2.1 if duel.tempest > 0.0 else clampf(velocity.length() / 5.5 + 0.35, 0.35, 1.25))
	world.set_grass_wake(eye_pos, wake_r, wake_s if not arena.visible else 0.0)
	fx.tick(dt, hero if gliding and not reduced_motion else null, world, sound)
	var r_idx: int = world.story.radio_index if (world.story and not arena.visible and not party.active and not (royale and royale.active)) else 3
	var br_alive: int = royale.alive_count() if (royale and royale.active) else 30
	var br_tens: bool = royale != null and royale.active and (br_alive <= 5 or royale.storm_edge > 0.05)
	var cur_spd := absf(car.speed) if driving else (absf(boat.speed) if boating else velocity.length())
	sound.tick(dt, cur_spd, driving, duel.danger, world.underwater_active, world.weather==Island.Weather.STORM, car.drifting, car.boosting or boat.boosting, r_idx, altitude, world.map_id, world.in_city(pos), gliding, boating, br_tens, br_alive)
	if arena.visible or (royale and royale.active):
		hud.queue_redraw()
		return
	unstuck_cooldown = maxf(0.,unstuck_cooldown-dt)
	if not duel.danger and recovery<=0.: hp = minf(max_hp(),hp+dt*3.45)
	update_navigation()
	var place := world.region(pos)
	if place!=region and region_time<=0.:
		region = place
		region_time = 3.6
	hud.queue_redraw()
