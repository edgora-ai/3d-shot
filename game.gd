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
const Sentinel = preload("res://games/skywake/sentinel.gd")
const Effects = preload("res://effects.gd")
const Sound = preload("res://sound.gd")
const Progress = preload("res://progress.gd")
const Royale = preload("res://royale.gd")
const Events = preload("res://events.gd")
const Chemistry = preload("res://chemistry.gd")
const Wanted = preload("res://wanted.gd")
const Interiors = preload("res://interiors.gd")
const Survival = preload("res://survival.gd")
const Shrines = preload("res://shrines.gd")
const Missions = preload("res://missions.gd")
const Metropolis = preload("res://metropolis.gd")
const WorldLife = preload("res://games/skywake/world_life.gd")
const Ecology = preload("res://games/skywake/ecology.gd")
const Story = preload("res://games/skywake/story.gd")
const CameraRig = preload("res://games/skywake/camera_rig.gd")
const PhotoMode = preload("res://games/skywake/photo_mode.gd")
const ShowroomController = preload("res://games/skywake/showroom_controller.gd")
const VehicleController = preload("res://games/skywake/vehicle_controller.gd")
const InteractController = preload("res://games/skywake/interact_controller.gd")
const ClimbController = preload("res://games/skywake/climb_controller.gd")
const InputRouter = preload("res://games/skywake/input_router.gd")
const LocomotionController = preload("res://games/skywake/locomotion_controller.gd")
const SessionController = preload("res://games/skywake/session_controller.gd")
const PlatLifecycle = preload("res://platform/lifecycle/app_lifecycle.gd")
const PlatRegistry = preload("res://platform/mode/mode_registry.gd")
const PlatDrawer = preload("res://platform/input/touch_settings_drawer.gd")
const HUD = preload("res://hud.gd")
enum Mode { TITLE, PLAY, PAUSE, MAP, DOWN, WIN, LOBBY, PARTY, STUDIO, GARAGE }
const UPGRADES = [
	{"id": "w0", "slot": 0, "cost": 120, "cat": "兵器淬炼", "name": "流岚刀 · 二阶「居合残月」", "desc": "斩击范围 +20%，终结技与时空反击挥出 15m 黄金月牙风刃"},
	{"id": "w1", "slot": 1, "cost": 120, "cat": "兵器淬炼", "name": "星弦弓 · 二阶「三矢追风」", "desc": "每次拉弓齐射三道光矢扇面，高空压制与爆发倍增"},
	{"id": "w2", "slot": 2, "cost": 120, "cat": "兵器淬炼", "name": "惊雷拳 · 二阶「雷暴连击」", "desc": "破韧效率 +35%，重击必定触发雷弧连锁感电"},
	{"id": "w3", "slot": 3, "cost": 120, "cat": "兵器淬炼", "name": "脉冲连铳 · 二阶「超频贯通」", "desc": "射速 +28%，释放金蓝高能脉冲束，伤害提升 22%"},
	{"id": "w4", "slot": 4, "cost": 160, "cat": "兵器淬炼", "name": "霞光散射器 · 二阶「龙息散弹」", "desc": "近距离多弹丸高爆击破，伤害 +22% 并增强破盾力"},
	{"id": "w5", "slot": 5, "cost": 180, "cat": "兵器淬炼", "name": "极昼光矛 · 二阶「贯穿超导」", "desc": "三体穿透超导狙击光束，爆头与破韧爆发大幅增强"},
	{"id": "w6", "slot": 6, "cost": 160, "cat": "兵器淬炼", "name": "引星轮 · 二阶「五星风暴」", "desc": "星弧弹射伤害 +22%，精准弱点追踪连击更迅猛"},
	{"id": "w7", "slot": 7, "cost": 140, "cat": "兵器淬炼", "name": "潮生铃 · 二阶「净域反震」", "desc": "施放护域震退周围敌人并反弹敌方能量弹"},
	{"id": "nitro", "slot": -1, "cost": 100, "cat": "赤隼车库", "name": "双涡轮氮气增压套件", "desc": "超频极速 +16%，氮气自动恢复速度提升 48%"},
	{"id": "drift", "slot": -1, "cost": 90, "cat": "赤隼车库", "name": "赛用漂移抓地悬挂", "desc": "弯道甩尾更敏锐，漂移氮气充能效率提升 50%"},
	{"id": "aero", "slot": -1, "cost": 110, "cat": "赤隼车库", "name": "飞翼矢量推进引擎", "desc": "F 键展翼飞行巡航极速与爬升率提升 30%"},
]
var mode := Mode.TITLE
var before_lobby := Mode.TITLE
var duo: Duo
var party := Party.new()
var royale: Royale
var cs_mode: CSDefusal
var events: Events
var chemistry: Chemistry
var wanted: Wanted
var interiors: Interiors
var survival: Survival
var shrines: Shrines
var missions: Missions
var metropolis: Metropolis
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
var mobile_ui := false
var mobile_hud: MobileTouchHUD
var touch_move := Vector2.ZERO
var touch_throttle := 0.0
var touch_fire_held := false
var touch_sprint := false
const FPS_CAPS := [30, 60, 90, 120]
const RENDER_SCALES := [0.65, 0.75, 0.85, 1.00]
var fps_cap_idx := 1
var render_scale_idx := -1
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
var climbing := false
var climb_normal := Vector2.UP
var climb_cooldown := 0.
var climb_push_t := 0.
var climb_tree := {}
var climb_tree_angle := 0.0
var climb_leap_t := 0.0
var climb_leap_rate := 0.0
var oxygen := 100.0
var aim_crime_cd := 0.0
var plunging := false
var plunge_height := 0.
var swimming := false
var crouching := false
var prone := false
var lean_dir := 0
var lean_blend := 0.0
var vault_t := 0.0
var vault_start := Vector3.ZERO
var vault_apex := Vector3.ZERO
var vault_end := Vector3.ZERO
var _prone_step_acc := 0.0
var stealth_hidden := false
var wasted_timer := 0.0
var wasted_fee := 0
var wasted_at_city := false
var busted_timer := 0.0
var busted_fine := 0
var wheel_open := false
var wheel_open_t := 0.0
var wheel_hover := 0
var riding := false
var mounted_stag_idx := -1
var mount_speed := 0.0
var mount_yaw := 0.0
var mount_spurs := 3
var mount_spur_cd := 0.0
var mount_spur_regen := 0.0
var shield_surfing := false
var surf_speed := 0.0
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
var aerial_focus := false
var driveby_cd := 0.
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
var fov_punch := 0.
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
var _air_surf_used := false
var _cit_heal_cd := {}
var _spar_cd := {}
var _tree_harvest_cd := {}
var mode_ctrl: CoreModeStateController
var lifecycle := PlatLifecycle.new()
var modes: PlatRegistry
var contracts_verified := false
var npc_menu := {"active": false, "kind": "", "idx": -1, "name": "", "pos": Vector3.ZERO, "opts": [], "timer": 0.0}

func _ready():
	var args := OS.get_cmdline_user_args()
	var is_touch_dev := OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios") or DisplayServer.is_touchscreen_available()
	mobile_ui = ("--mobile-ui" in args) or (is_touch_dev and not ("--no-mobile-ui" in args))
	if OS.has_feature("mobile"):
		performance_mode = true
	SessionController.ready_boot(self)
	if not headless_test or mobile_ui:
		var touch_layer := CanvasLayer.new()
		touch_layer.layer = 10
		add_child(touch_layer)
		mobile_hud = MobileTouchHUD.new()
		mobile_hud.game = self
		touch_layer.add_child(mobile_hud)
	if OS.has_feature("mobile") and not headless_test:
		PlatLifecycle.apply_mobile_boot_defaults(true)
		get_tree().set_quit_on_go_back(false)
		Engine.max_physics_steps_per_frame = 2
		if not performance_mode:
			set_quality(true)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func mode_registry() -> PlatRegistry:
	if modes == null:
		modes = PlatLifecycle.build_default_registry(self)
	return modes

func dispatch_mode_event(event_name: String) -> Dictionary: return SessionController.dispatch_mode_event(self, event_name)

func get_mode_snapshot() -> Dictionary:
	return {
		"mode_state": mode_ctrl.state() if mode_ctrl else "UNINITIALIZED",
		"contracts_verified": contracts_verified,
		"locomotion": {"grounded": grounded, "gliding": gliding, "climbing": climbing, "swimming": swimming, "crouching": crouching, "prone": prone},
		"vehicle": {"driving": driving, "boating": boating, "riding": riding},
		"combat": {"aim": aim, "fire": fire, "hp": hp, "stamina": stamina},
	}

func build_spirit(): SessionController.build_spirit(self)

func tick_spirit(dt: float): SessionController.tick_spirit(self, dt)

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

func exit_boat_force(): VehicleController.exit_boat_force(self)

func _exit_tree():
	Sentinel.clear_caches()
	Boat.clear_caches()
	Metropolis.clear_caches()
	Arena.clear_caches()
	Interiors.clear_caches()
	Vehicle.clear_caches()
	Royale.clear_caches()
	AvatarTacticalRig.clear_caches()
	CSDefusal.clear_caches()
	Events.clear_caches()
	WorldLife.clear_caches()
	Ecology.clear_caches()
	Story.clear_caches()
	if is_instance_valid(world):
		world.atlas = null
		world.map_texture = null
		world.shade_map = null
	if is_instance_valid(hud):
		hud.veil = null
		hud.shade = null
		hud.footing = null
		hud.vignette = null
		hud.chrono_vignette = null
		hud.storm_vignette = null

func on_enter_instanced_mode():
	reset_locomotion_state()
	if missions and missions.has_method("rebuild"):
		missions.rebuild()
	if events and events.has_method("clear_active_events"):
		events.clear_active_events()
	if wanted: wanted.clear_wanted()
	if chemistry:
		chemistry.release_grab(true)
		if chemistry.has_method("cancel_stasis"): chemistry.cancel_stasis()
		elif chemistry.has_method("_release_stasis"): chemistry._release_stasis()
	if survival:
		survival.temp_state = 0
	npc_menu.active = false
	stunt_toast_time = 0.0

func can_combat_action() -> bool:
	return not driving and not boating and not climbing and not riding and not shield_surfing and not swimming and not plunging and not wheel_open and not photo_mode and (not prone or (royale != null and royale.active))

func in_safe_interior(allow_mart := false) -> bool:
	if interiors == null or interiors.current_interior.is_empty(): return false
	if allow_mart and interiors.current_interior.contains("24H"): return false
	return true

func _hydrate_sky_relics():
	if not world: return
	for sri in world.sky_relics.size():
		if sri in progress.sky_relics:
			world.sky_relics[sri].collected = true
			if is_instance_valid(world.sky_relics[sri].node):
				(world.sky_relics[sri].node as Node3D).visible = false

func _sync_saved_paint_label():
	if not progress.car_custom_paint.is_empty():
		var cat := garage_paint_catalog()
		for pt in cat:
			if String(pt.hex).to_lower() == progress.car_custom_paint.to_lower():
				garage_paint_name = String(pt.name)
				return
	var cat0 := garage_paint_catalog()
	var idx := clampi(car.color_index if car else 0, 0, mini(Vehicle.PAINTS.size() - 1, cat0.size() - 1))
	if idx >= 0 and idx < cat0.size():
		garage_paint_name = String(cat0[idx].name)

func reset_locomotion_state(): LocomotionController.reset_locomotion_state(self)

func change_map(next_id: int): SessionController.change_map(self, next_id)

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
	hero.equip(preview_slot if preview_slot < Avatar.NAMES.size() else 0)
	hero.animate(.04,0.,false,false,true,0.,0,0.,0.)
	hero.reset_physics_interpolation()
	frame_studio()

func open_studio():
	ShowroomController.open_studio(self)

func _on_viewport_resized():
	sync_render_scale()
	frame_studio()

func sync_render_scale(refresh_world := true):
	var vp := get_viewport()
	if not vp: return
	var phys_w := float(vp.size.x)
	var live_gpu := DisplayServer.get_name() != "headless" and not headless_test
	var is_hidpi := live_gpu and (DisplayServer.screen_get_scale() >= 1.5 or phys_w > 1600.0)
	if live_gpu:
		# Real Apple Silicon / desktop / mobile GPU playback: locked 60+ FPS with crisp scaling!
		var is_fwd_plus := RenderingServer.get_current_rendering_method() == "forward_plus"
		var is_gles3 := RenderingServer.get_current_rendering_method() == "gl_compatibility"
		var is_mob := OS.has_feature("mobile") or not is_fwd_plus
		var cap_w := (880.0 if (OS.has_feature("mobile") and performance_mode) else (1020.0 if performance_mode else 1280.0)) if is_mob else (960.0 if performance_mode else 1280.0)
		if (is_mob or is_mobile_ui()) and render_scale_idx >= 0 and render_scale_idx < RENDER_SCALES.size():
			vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if is_fwd_plus else Viewport.SCALING_3D_MODE_BILINEAR
			vp.fsr_sharpness = 0.25
			vp.scaling_3d_scale = float(RENDER_SCALES[render_scale_idx])
		elif is_hidpi or performance_mode or is_mob:
			vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if is_fwd_plus else Viewport.SCALING_3D_MODE_BILINEAR
			vp.fsr_sharpness = 0.25
			vp.scaling_3d_scale = clampf(cap_w / maxf(phys_w, 960.0 if is_mob else 1280.0), 0.62, 0.80 if performance_mode else 0.92)
		else:
			vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
			vp.scaling_3d_scale = 1.0
		if is_instance_valid(camera):
			camera.far = 2200.0 if ((OS.has_feature("mobile") or is_gles3) and performance_mode) else 9600.0
		vp.msaa_3d = Viewport.MSAA_DISABLED
		if RenderingServer.get_current_rendering_method() != "gl_compatibility":
			vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED if (is_mob and performance_mode) else Viewport.SCREEN_SPACE_AA_FXAA
		vp.use_taa = false
		if refresh_world and world and not (cs_mode and cs_mode.active):
			world.apply_realtime_budget(true, performance_mode)
	else:
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		vp.scaling_3d_scale = .72 if performance_mode else 1.
		vp.msaa_3d = Viewport.MSAA_DISABLED if performance_mode else Viewport.MSAA_2X
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
		vp.use_taa = false
		if refresh_world and world and not (cs_mode and cs_mode.active):
			world.apply_realtime_budget(false, performance_mode)

func frame_studio(dt := 0.):
	ShowroomController.frame_studio(self, dt)

func studio_input(event: InputEvent):
	ShowroomController.studio_input(self, event)

func max_hp() -> float:
	if royale and royale.active: return 100.
	if party.active: return Pilot.LIFE
	if arena.visible and arena.match_id==Arena.Match.DUO: return Duo.Trial.HEALTH
	return 100.+floorf(progress.shards.size()/3.)*6.+(shrines.shrine_hp_bonus if shrines else 0.)

func focus() -> Vector3:
	return Vector3(pos.x,altitude+(0.34 if prone else (0.72 if crouching else 1.04)),pos.y)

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
	ShowroomController.open_garage(self)

func frame_garage(dt := 0.0):
	ShowroomController.frame_garage(self, dt)

func extra_floor_at(xz: Vector2, alt: float) -> float:
	if arena.visible or (party.active and not (party.field and party.field.roaming)): return -INF
	var best := -INF
	if interiors and interiors.visible: best = maxf(best, interiors.floor_height(xz, alt))
	if shrines and shrines.visible: best = maxf(best, shrines.floor_height(xz, alt))
	if metropolis and metropolis.visible: best = maxf(best, metropolis.deck_height(xz, alt))
	if world.story and world.story.visible and world.story.has_method("pier_floor_height"):
		best = maxf(best, world.story.pier_floor_height(xz, alt))
	if world.ecology and world.ecology.visible:
		if world.ecology.has_method("stunt_ramp_height"):
			best = maxf(best, world.ecology.stunt_ramp_height(xz, alt))
		if world.ecology.has_method("camp_deck_height"):
			best = maxf(best, world.ecology.camp_deck_height(xz, alt))
	return best

func _push_out_local_obb(xz: Vector2, center: Vector2, half: Vector2, yv: float, rad: float) -> Dictionary:
	var d := xz - center
	var ca := cos(yv); var sa := sin(yv)
	var lx := d.x * ca - d.y * sa
	var lz := d.x * sa + d.y * ca
	var ex := half.x + rad; var ez := half.y + rad
	if absf(lx) >= ex or absf(lz) >= ez:
		return {"hit": false, "pos": xz}
	if ex - absf(lx) < ez - absf(lz):
		lx = ex if lx >= 0.0 else -ex
	else:
		lz = ez if lz >= 0.0 else -ez
	return {"hit": true, "pos": Vector2(center.x + lx * ca + lz * sa, center.y - lx * sa + lz * ca)}

func garage_paint_catalog() -> Array[Dictionary]:
	return ShowroomController.garage_paint_catalog(self)

func select_garage_paint(idx: int):
	ShowroomController.select_garage_paint(self, idx)

func garage_input(event: InputEvent):
	ShowroomController.garage_input(self, event)

func save():
	if party.active: return
	if car: progress.car_paint = car.color_index
	if survival: progress.survival_bag = survival.bag.duplicate()
	if progress.read_error!=OK: notify("原存档无法读取，已停止自动保存以保护原文件",6.)
	elif progress.save()!=OK: notify("存档未能写入，请检查磁盘空间和目录权限",6.)

func set_quality(fast: bool):
	performance_mode = fast
	world.set_detail(fast)
	sync_render_scale()

func apply_mobile_perf_prefs(f_idx: int, rs_idx: int) -> void:
	var nf := clampi(f_idx, 0, FPS_CAPS.size() - 1)
	var nrs := clampi(rs_idx, -1, RENDER_SCALES.size() - 1)
	var scale_changed := nrs != render_scale_idx
	fps_cap_idx = nf
	render_scale_idx = nrs
	if OS.has_feature("mobile") or is_mobile_ui():
		Engine.max_fps = int(FPS_CAPS[fps_cap_idx])
	if scale_changed:
		sync_render_scale(false)

func preferences_path() -> String:
	return progress.path.get_basename()+"-settings.cfg"

func load_preferences():
	var fields := ["reduced_motion","muted","performance","sensitivity","runner","outfit","finish","difficulty","team_size","bgm_volume","sfx_volume"]
	preferences_error = Progress.load_config(preferences,preferences_path(),{"options":fields,"mobile":PlatDrawer.MOBILE_PREF_KEYS,"cs":CSMatchMeta.CS_PREF_KEYS})
	settings_saved = preferences_error==OK
	if not settings_saved: return
	var motion: Variant = preferences.get_value("options","reduced_motion",false)
	var muted: Variant = preferences.get_value("options","muted",false)
	var fast: Variant = preferences.get_value("options","performance",OS.has_feature("mobile"))
	var level: Variant = preferences.get_value("options","sensitivity",11)
	var runner: Variant = preferences.get_value("options","runner",0)
	var outfit: Variant = preferences.get_value("options","outfit",0)
	var finish: Variant = preferences.get_value("options","finish",0)
	var difficulty: Variant = preferences.get_value("options","difficulty",1)
	var team_size: Variant = preferences.get_value("options","team_size",3)
	var bgm_v: Variant = preferences.get_value("options","bgm_volume",1.0)
	var sfx_v: Variant = preferences.get_value("options","sfx_volume",1.0)
	if difficulty is int and difficulty>=0 and difficulty<Arena.LEVELS.size(): arena.difficulty = difficulty
	if team_size is int and team_size in Arena.SIZES: arena.team_size = team_size
	if runner is int and runner>=0 and runner<Avatar.RUNNERS.size(): hero.runner = runner
	if outfit is int and outfit>=0 and outfit<Avatar.OUTFITS.size(): hero.outfit = outfit
	if finish is int and finish>=0 and finish<Avatar.FINISHES.size(): hero.finish = finish
	if motion is bool: reduced_motion = motion
	if muted is bool: sound.muted = muted or DisplayServer.get_name()=="headless"
	if bgm_v is float or bgm_v is int: sound.bgm_volume = clampf(float(bgm_v), 0.0, 1.25)
	if sfx_v is float or sfx_v is int: sound.sfx_volume = clampf(float(sfx_v), 0.0, 1.25)
	if fast is bool: set_quality(fast)
	if level is int: sensitivity = clampi(level,4,24)/4000.
	if cs_mode: CSMatchMeta.load_cs_prefs(cs_mode, preferences)

func save_preferences() -> bool:
	settings_saved = preferences_error==OK and Progress.save_config(preferences,preferences_path())==OK
	return settings_saved

func remember(option: String, value: Variant):
	preferences.set_value("options",option,value)
	if not save_preferences(): notify("设置未能保存，仅本次有效",4.)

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
	if royale and royale.active:
		royale.on_fire_input(false)
	jump_buffer = 0.

func release_controls():
	space_held = false
	keys.clear()
	touch_move = Vector2.ZERO
	touch_throttle = 0.0
	touch_fire_held = false
	touch_sprint = false
	if is_instance_valid(mobile_hud):
		mobile_hud.reset_touches()
	party.edges = 0
	if cs_mode:
		cs_mode._action_hold = false
		cs_mode.scoreboard_open = false
	cancel_actions()

func is_mobile_ui() -> bool:
	return mobile_ui

func apply_weapon_finish_to(node: Node, finish_idx: int) -> void:
	SkywakeCosmetics.apply_weapon_finish(node, finish_idx)

func switch(to: Mode):
	SessionController.switch_mode(self, to)
	if not headless_test and is_mobile_ui():
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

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
	if from_title and not headless_test and is_mobile_ui() and is_instance_valid(mobile_hud):
		mobile_hud.trigger_warmup("正在载入风屿开放世界...")
	region_time = 3.9
	region = world.region(pos, altitude)
	sound.play("gong",-11.,1.12)

func clear_battle():
	duel.clear_shots()
	for bot in duel.foes+duel.allies:
		if is_instance_valid(bot): bot.queue_free()
	for rd in duel.ragdolls:
		if is_instance_valid(rd): rd.queue_free()
	duel.ragdolls.clear()
	if fx: fx.clear()

func peer_online(id: int) -> bool:
	var transport := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if id<=0 or not transport or id not in multiplayer.get_peers(): return false
	var remote := transport.get_peer(id)
	return remote!=null and remote.get_state()==ENetPacketPeer.STATE_CONNECTED

func open_lobby(squad := false):
	if wanted and wanted.stars > 0:
		notify("警方追捕中无法进入联机大厅！请先甩开追兵", 2.6)
		return
	if driving or boating or riding:
		notify("停稳离开载具后再进入大厅")
		return
	before_lobby = mode
	keys.clear()
	party.original_size = arena.team_size
	party.original_level = arena.difficulty
	switch(Mode.PARTY if squad else Mode.LOBBY)

func party_input(event: InputEvent): InputRouter.party_input(self, event)

func lobby_input(event: InputEvent): InputRouter.lobby_input(self, event)

func pause_game(paused: bool):
	if duo.active: duo.set_paused(paused)
	else: switch(Mode.PAUSE if paused else Mode.PLAY)

func battle(id: Arena.Match): SessionController.battle(self, id)

func park_solo(): SessionController.park_solo(self)

func enter_party(roaming: bool): SessionController.enter_party(self, roaming)

func resume_after_transfer():
	# A frame can render between the transfer input and the next physics tick.
	place_hero(world.footing(pos,BODY_RADIUS))
	hero.animate(1./Engine.physics_ticks_per_second,velocity.length(),not grounded,gliding,false,0.,0,dodge*4.,0.)
	camera_step(0.,true)
	switch(Mode.PLAY)

func leave_battle(): SessionController.leave_battle(self)

func unstuck(): LocomotionController.unstuck(self)

func _notification(what: int):
	if lifecycle != null: lifecycle.handle_notification(self, what)

func _input(event: InputEvent):
	if is_instance_valid(mobile_hud) and mobile_hud.handle_input(event):
		get_viewport().set_input_as_handled()
		return
	if mode in [Mode.DOWN, Mode.WIN] and hud and hud.handle_scorecard_click(event):
		get_viewport().set_input_as_handled()
		return
	InputRouter.handle_input(self, event)

func route_input(event: InputEvent): InputRouter.handle_input(self, event)

func confirm(): InputRouter.confirm(self)

func _finish_wasted_or_busted(is_bust: bool): SessionController.finish_wasted_or_busted(self, is_bust)

func _pause_click(p: Vector2) -> bool: return InputRouter.pause_click(self, p)

var _capturing_photo := false

func toggle_photo_mode(): PhotoMode.toggle(self)

func _apply_photo_filter(): PhotoMode.apply_filter(self)

func capture_photo():
	if _capturing_photo: return
	_capturing_photo = true
	sound.play("casing", -8., 1.65)
	var prev_ui := photo_ui
	var prev_mh := is_instance_valid(mobile_hud) and mobile_hud.visible
	photo_flash = 0.0
	photo_ui = false
	if is_instance_valid(mobile_hud): mobile_hud.visible = false
	hud.queue_redraw()
	await RenderingServer.frame_post_draw
	if is_inside_tree() and get_viewport():
		var stamp := Time.get_datetime_string_from_system().replace(":", "-")
		var path := "user://skywake_photo_%s.png" % stamp
		get_viewport().get_texture().get_image().save_png(path)
		stunt_toast = "摄影大片已保存 · " + path.get_file()
		stunt_toast_time = 2.6
		stunt_toast_col = Color("ffdc86")
	photo_ui = prev_ui
	if is_instance_valid(mobile_hud): mobile_hud.visible = prev_mh
	photo_flash = 1.0
	_capturing_photo = false

func _tick_photo_mode(dt: float): PhotoMode.tick(self, dt)

func equip(id: int):
	if driving or id==hero.selected: return
	if party.active: party.edges &= ~(Pilot.PRESS|Pilot.RELEASE)
	duel.reset_action()
	duel.cooldown = minf(.14,duel.cooldown)
	hero.equip(id)
	hero.set_tier2(royale.has_tier2(id) if (royale and royale.active) else progress.has_weapon_tier2(id))
	sound.play("click",-16.,1.+.094*id)

func axis(negative: Key, positive: Key) -> float:
	var v := float(keys.has(positive)) - float(keys.has(negative))
	if negative == KEY_A and positive == KEY_D:
		v = clampf(v + touch_move.x, -1.0, 1.0)
	elif negative == KEY_W and positive == KEY_S:
		v = clampf(v + touch_move.y, -1.0, 1.0)
	elif negative == KEY_S and positive == KEY_W:
		if (driving or boating) and absf(touch_throttle) > 0.01:
			v = clampf(v + touch_throttle, -1.0, 1.0)
		else:
			v = clampf(v - touch_move.y + touch_throttle, -1.0, 1.0)
	return v

func input_axes() -> Vector2:
	var v := Vector2(axis(KEY_A, KEY_D), axis(KEY_W, KEY_S))
	if touch_move.length_squared() > 0.0001 and not (keys.has(KEY_A) or keys.has(KEY_D) or keys.has(KEY_W) or keys.has(KEY_S)):
		return v.limit_length(1.0)
	return v.normalized()

func wish() -> Vector2:
	return input_axes().rotated(-yaw)

func dash_direction() -> Vector2:
	var direction := wish()
	return Vector2.UP.rotated(-yaw) if direction.is_zero_approx() else direction

func dash():
	if driving or boating or riding or swimming or plunging or dodge_cooldown>DASH_BUFFER or stamina<DASH_COST: return
	if shield_surfing:
		shield_surfing = false
		hero.surfing = false
	if climbing:
		_detach_climb(true)
	var direction := dash_direction()
	if dodge_cooldown>0.:
		queued_dash = direction
		return
	begin_dash(direction)

func begin_dash(direction: Vector2): LocomotionController.begin_dash(self, direction)

func trigger_perfect_dodge(): LocomotionController.trigger_perfect_dodge(self)

func open_weapon_wheel(open := true):
	wheel_open = open
	wheel_open_t = 0.0
	wheel_hover = hero.selected
	if open:
		if missions: missions.phone_open = false
		npc_menu.active = false
		fire = false
		aim = false
		keys.clear()
	if not headless_test:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if (open or is_mobile_ui()) else Input.MOUSE_MODE_CAPTURED
	sound.play("click", -12.0, 1.25 if open else 0.9)
	hud.queue_redraw()

func close_weapon_wheel(apply := true):
	if not wheel_open: return
	wheel_open = false
	wheel_open_t = 0.0
	if apply:
		equip(wheel_hover)
		sound.play("orb", -13.0, 1.22)
	if not headless_test and mode == Mode.PLAY:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if is_mobile_ui() else Input.MOUSE_MODE_CAPTURED
	hud.queue_redraw()

func trigger_busted(): SessionController.trigger_busted(self)

func hurt(amount: float, incoming := Vector2.ZERO, bypass_invuln := false): SessionController.hurt(self, amount, incoming, bypass_invuln)

func damage_bearing() -> Vector2:
	return hit_from.rotated(yaw) if red_edge>0. else Vector2.ZERO

func is_spot_clear(p: Vector2, alt: float, radius: float) -> bool: return LocomotionController.is_spot_clear(self, p, alt, radius)

func safe_spot(center: Vector2, radius: float, offset: float) -> Vector2: return LocomotionController.safe_spot(self, center, radius, offset)

func call_car(): VehicleController.call_car(self)

func can_light() -> int:
	for i in Island.SITES.size():
		if i in progress.lit or (i==5 and progress.lit.size()<5): continue
		if pos.distance_to(Island.SITES[i])<9. and duel.remaining(i)==0: return i
	return -1

func interact(): InteractController.interact(self)

func _exit_car_to(spot: Vector2, floor_y: float): VehicleController.exit_car_to(self, spot, floor_y)

func _can_board_target(target_p: Vector3) -> bool: return VehicleController.can_board_target(self, target_p)

func _enter_car(): VehicleController.enter_car(self)

func _open_npc_menu(kind: String, idx: int, label: String, at_pos: Vector3, opts: Array): InteractController.open_npc_menu(self, kind, idx, label, at_pos, opts)

func _pin_nearest_shard() -> String: return InteractController.pin_nearest_shard(self)

func _pick_npc_option(opt: int): InteractController.pick_npc_option(self, opt)

func _board_boat(): VehicleController.board_boat(self)

func world_interact_hint() -> String: return InteractController.world_interact_hint(self)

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
	if missions:
		var mw: Vector2 = missions.current_waypoint()
		if mw.is_finite(): return mw
	if events:
		var ew: Vector2 = events.current_waypoint()
		if ew.is_finite(): return ew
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
		mi.visibility_range_end = 260.0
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
	# Floating Sky Island Relics (+120 Wind Island Credits + Full Restore + Persistent!)
	var hero_p := car.position if driving else hero.position
	for sri in world.sky_relics.size():
		var sr: Dictionary = world.sky_relics[sri]
		if sr.collected: continue
		if hero_p.distance_to(sr.pos) < (5.5 if driving else 4.2):
			sr.collected = true
			if not progress.sky_relics.has(sri):
				progress.sky_relics.append(sri)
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

func relocate(p: Vector2): LocomotionController.relocate(self, p)

func travel(id: int): LocomotionController.travel(self, id)

func rally(): VehicleController.rally(self)

func reset_rally_car(): VehicleController.reset_rally_car(self)

func show_gate(): VehicleController.show_gate(self)

func stop_rally(): VehicleController.stop_rally(self)

func wrong_way() -> bool: return VehicleController.wrong_way(self)

func clock_text(seconds: float) -> String: return VehicleController.clock_text(seconds)

func space_down() -> bool:
	return keys.has(KEY_SPACE) or (not headless_test and mode == Mode.PLAY and Input.is_physical_key_pressed(KEY_SPACE))

func _fire_driveby(): VehicleController.fire_driveby(self)

func ride(dt: float): VehicleController.ride(self, dt)

func steer_boat(dt: float): VehicleController.steer_boat(self, dt)

func place_hero(land: float):
	hero.position = Vector3(pos.x,altitude,pos.y)
	hero.motion = velocity
	hero.rise = vertical
	hero.aim_pitch = pitch
	hero.swimming = swimming
	var normal := Vector3.UP if land>world.height(pos)+.04 else world.slope(pos)
	var right := Vector3.FORWARD.cross(normal).normalized()
	shadow.basis = Basis(right,normal,right.cross(normal)).scaled_local(Vector3(0.68,1.,0.62))
	shadow.position = Vector3(pos.x,land+.058,pos.y)
	var hide_blob: bool = RenderingServer.get_current_rendering_method() == "gl_compatibility" and not headless_test and world and world.sun and world.sun.shadow_enabled and not world.underwater_active and altitude-land < 0.8
	shadow.visible = not swimming and altitude-land<4. and not hide_blob

func start_plunge(allow_air := false): ClimbController.start_plunge(self, allow_air)

func _probe_climb_wall(from_xz: Vector2, alt: float, dir2: Vector2) -> Dictionary: return ClimbController.probe_climb_wall(self, from_xz, alt, dir2)

func _start_tree_climb(tr: Dictionary): ClimbController.start_tree_climb(self, tr)

func _detach_climb(push_back := true): ClimbController.detach_climb(self, push_back)

func _climb_leap(): ClimbController.climb_leap(self)

func _mantle_ledge(): ClimbController.mantle_ledge(self)

func mount_stag(idx: int): VehicleController.mount_stag(self, idx)

func dismount_stag(): VehicleController.dismount_stag(self)

func ride_stag(dt: float): VehicleController.ride_stag(self, dt)

func walk(dt: float): LocomotionController.walk(self, dt)

func camera_blocked(eye: Vector3) -> bool: return CameraRig.camera_blocked(self, eye)

func camera_clearance(anchor: Vector3, axis_dir: Vector3, reach: float) -> float: return CameraRig.camera_clearance(self, anchor, axis_dir, reach)

func _process(_dt: float):
	if mode!=Mode.PLAY: return
	if cs_mode and cs_mode.active and is_physics_processing():
		cs_mode.render_sync(_dt)
		return
	if not camera or not is_physics_processing(): return
	var weight := Engine.get_physics_interpolation_fraction() if view_tick==Engine.get_physics_frames() and get_tree().physics_interpolation else 1.
	present_view(weight)

func present_view(weight: float): CameraRig.present_view(self, weight)

func kick_camera_recoil(amount: float):
	if reduced_motion: return
	recoil_pitch = minf(0.14, recoil_pitch + amount)

func camera_step(dt: float, snap := false): CameraRig.camera_step(self, dt, snap)

func _physics_process(dt: float): SessionController.physics_tick(self, dt)
