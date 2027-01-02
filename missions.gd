extends Node3D

# ==============================================================================
# 《风屿行者》GTA 智联手机任务与支线接单系统 (Gap #11)
#   - 开放世界按 Tab 掏出/收起右下角「镜海智联手机」（不暂停世界！）
#   - 1. 出租车实车接单 (TAXI FARE)：自动分配「镜海霓虹出租车」接乘客 -> 限时送达 -> MISSION PASSED +220 币
#   - 2. 街头黑帮悬赏清剿 (BOUNTY CONTRACT)：刷新 3 名叛乱守卫与违禁补给箱 -> 肃清 -> MISSION PASSED +320 币
#   - 3. 紧急医疗极速专递 (EXPRESS COURIER)：3 站限时都会穿环极速冲刺 -> MISSION PASSED +260 币
# ==============================================================================

const Art = preload("res://platform/render/art.gd")
const Island = preload("res://island.gd")
const PASSENGER_SCENE = preload("res://assets/chars/muyu_pro.glb")

const JOBS = [
	{"id": "taxi", "name": "镜海出租车接单", "sub": "驾驶霓虹出租车接送乘客 · +220 币", "col": "ffe058"},
	{"id": "bounty", "name": "街头黑帮悬赏清剿", "sub": "歼灭 3 名叛乱机甲据点 · +320 币", "col": "ff6254"},
	{"id": "courier", "name": "紧急医疗极速专递", "sub": "55s 连续穿越 3 处都会站点 · +260 币", "col": "5ef8c4"},
]

var game: Node
var world: Island
var art := Art.new()
var time := 0.0

var phone_open := false
var active_job := ""  # "", "taxi", "bounty", "courier"
var stage := 0
var timer := 0.0
var title := ""
var objective := ""
var target_xz := Vector2.INF
var completed_count := 0
var _prev_chassis := ""

# GTA Classic «MISSION PASSED» Banner State
var pass_banner_t := 0.0
var pass_title := ""
var pass_sub := ""
var pass_reward := 0

# Live 3D mission props (pickup/dropoff beacon, passenger NPC, courier checkpoints, bounty foes)
var _beacon: Node3D = null
var _passenger: Node3D = null
var _pass_skel: Skeleton3D = null
var _pass_ap: AnimationPlayer = null
var _pass_lu := -1
var _pass_ru := -1
var _pass_rlo := -1
var _bounty_foes: Array = []
var _courier_pts: Array[Vector2] = []

func setup(owner: Node):
	game = owner
	rebuild()

func rebuild():
	_clear_mission_nodes()
	active_job = ""
	stage = 0
	timer = 0.0
	target_xz = Vector2.INF
	phone_open = false
	_prev_chassis = ""
	if game and game.progress:
		completed_count = maxi(completed_count, int(game.progress.missions_done))
	world = game.world if game else null

func _clear_mission_nodes():
	if is_instance_valid(_beacon): _beacon.queue_free()
	_beacon = null
	if is_instance_valid(_passenger): _passenger.queue_free()
	_passenger = null
	_pass_skel = null
	_pass_lu = -1; _pass_ru = -1; _pass_rlo = -1
	for bf in _bounty_foes:
		if is_instance_valid(bf):
			if game and game.duel: game.duel.foes.erase(bf)
			(bf as Node3D).queue_free()
	_bounty_foes.clear()
	_courier_pts.clear()

func cancel_active():
	var was_taxi := active_job == "taxi"
	_clear_mission_nodes()
	active_job = ""
	stage = 0
	timer = 0.0
	target_xz = Vector2.INF
	phone_open = false
	if was_taxi: _restore_prev_chassis()

func toggle_phone() -> bool:
	if not game or game.arena.visible or game.party.active or game.duo.active or (game.royale and game.royale.active):
		phone_open = false
		return false
	phone_open = not phone_open
	if game.sound: game.sound.play("click", -12.0, 1.24 if phone_open else 0.88)
	return phone_open

func _spawn_beacon(xz: Vector2, hex: String):
	if is_instance_valid(_beacon): _beacon.queue_free()
	var gy: float = maxf(world.height(xz), world.deck_height(xz, 260.0))
	var root := art.node(self, Vector3(xz.x, gy, xz.y))
	var ring := art.piece(root, "ring", Vector3(0.0, 0.24, 0.0), Vector3(5.6, 0.18, 5.6), hex, 3.8)
	var col := art.piece(root, "tube", Vector3(0.0, 5.0, 0.0), Vector3(0.32, 10.0, 0.32), hex, 2.4)
	for p in [ring, col]:
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.visibility_range_end = 420.0
	_beacon = root

func _spawn_passenger(xz: Vector2):
	if is_instance_valid(_passenger): _passenger.queue_free()
	_pass_skel = null
	_pass_ap = null
	_pass_lu = -1; _pass_ru = -1; _pass_rlo = -1
	var gy: float = maxf(world.height(xz), world.deck_height(xz, world.height(xz) + 3.0))
	if world.in_city(xz) and xz.distance_to(Island.CITY) < 68.0:
		gy += 0.19
	var root := art.node(self, Vector3(xz.x, gy, xz.y))
	var inst := PASSENGER_SCENE.instantiate() as Node3D
	inst.scale = Vector3.ONE * 0.965
	var aps := inst.find_children("*", "AnimationPlayer", true, false)
	if not aps.is_empty():
		_pass_ap = aps[0] as AnimationPlayer
		_pass_ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		for aname in _pass_ap.get_animation_list():
			if "idle" in String(aname).to_lower():
				var an := _pass_ap.get_animation(aname)
				if an: an.loop_mode = Animation.LOOP_LINEAR
				_pass_ap.play(aname)
				_pass_ap.advance(0.0)
				break
	var skels := inst.find_children("*", "Skeleton3D", true, false)
	if not skels.is_empty():
		_pass_skel = skels[0] as Skeleton3D
		_pass_lu = _pass_skel.find_bone("J_Bip_L_UpperArm")
		_pass_ru = _pass_skel.find_bone("J_Bip_R_UpperArm")
		_pass_rlo = _pass_skel.find_bone("J_Bip_R_LowerArm")
	var anime_sh: Shader = preload("res://shaders/anime_char.gdshader")
	var anime_op_sh: Shader = preload("res://shaders/anime_char_opaque.gdshader")
	for mi_n in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := mi_n as MeshInstance3D
		if not mi or not mi.mesh: continue
		var mln := mi.name.to_lower()
		if "skywake" in mln or "aero" in mln:
			mi.visible = false
			continue
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 120.0
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s)
			if not m is StandardMaterial3D: continue
			var src_m := m as StandardMaterial3D
			var mlow := src_m.resource_name.to_lower()
			var use_a := src_m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or "lash" in mlow or "brow" in mlow or "hair" in mlow
			var sm := ShaderMaterial.new()
			sm.shader = anime_sh if use_a else anime_op_sh
			sm.set_shader_parameter("has_tex", src_m.albedo_texture != null)
			if src_m.albedo_texture: sm.set_shader_parameter("albedo_tex", src_m.albedo_texture)
			if use_a: sm.set_shader_parameter("use_alpha", true)
			var mtype := 3 if ("eye" in mlow or "highlight" in mlow) else (2 if "hair" in mlow else (1 if ("skin" in mlow or "face" in mlow) else 0))
			sm.set_shader_parameter("albedo_tint", src_m.albedo_color)
			sm.set_shader_parameter("mat_type", mtype)
			mi.set_surface_override_material(s, sm)
	root.add_child(inst)
	_passenger = root

func _safe_job_spot(seed_xz: Vector2) -> Vector2:
	if game != null and game.has_method("safe_spot"):
		var s: Vector2 = game.safe_spot(seed_xz, 1.8, 6.0)
		if s.is_finite(): return s
	return seed_xz

func _region_label() -> String:
	if world == null: return "镜海"
	if world.map_id == Island.MapId.DESERT: return "赤阳沙海"
	if world.map_id == Island.MapId.FROST: return "凛冬雪原"
	return "镜海"

func start_job(idx: int) -> bool:
	if not game or not world or idx < 0 or idx >= JOBS.size(): return false
	if game.arena.visible or game.party.active or game.duo.active or (game.royale and game.royale.active): return false
	if idx == 0 and game.interiors != null and not game.interiors.current_interior.is_empty():
		game.notify("请先走出室内再呼叫出租车接单！", 2.4)
		return false
	if idx == 0 and ((game.driving and (game.car.aero_mode or game.car.airborne)) or game.boating or game.climbing or game.swimming or game.riding or game.racing or game.gliding):
		game.notify("请先安全着陆并处于地面状态，再呼叫出租车接单！", 2.6)
		return false
	if active_job == "taxi" and idx != 0:
		_restore_prev_chassis()
	phone_open = false
	_clear_mission_nodes()
	stage = 0
	if idx == 0:
		# Job 1: GTA Taxi Fare Service (biome-adapted labels & terrain-validated pickup!)
		var region_n := _region_label()
		active_job = "taxi"
		title = "%s出租车接单" % region_n
		timer = 65.0
		if game.car.chassis_kind != "taxi":
			_prev_chassis = game.car.chassis_kind
			game.car.set_chassis("taxi")
			if not game.driving:
				var spot: Vector2 = game.safe_spot(game.pos, 2.0, 4.6)
				if spot.is_finite():
					game.car.park(world, spot, game.yaw)
		var pick_pool: Array = [
			Island.CITY + Vector2(12.0, 32.0),
			Island.CITY + Vector2(-42.0, 68.0),
			Island.CITY + Vector2(68.0, -40.0),
			Island.START + Vector2(18.0, -24.0),
			Island.SITES[1] + Vector2(22.0, 14.0),
		] if world.map_id == Island.MapId.PACIFIC else [
			Island.SITES[0] + Vector2(20.0, -18.0),
			Island.SITES[1] + Vector2(22.0, 14.0),
			Island.SITES[3] + Vector2(-24.0, 18.0),
			Island.SITES[4] + Vector2(18.0, -22.0),
			Island.START + Vector2(22.0, -26.0),
		]
		var pick_xz := _safe_job_spot(Vector2(pick_pool[completed_count % pick_pool.size()]))
		target_xz = pick_xz
		objective = "驾出租车前往指定接客点 (连单 +%d%%)" % mini(100, completed_count * 15)
		_spawn_beacon(pick_xz, "ffe058")
		_spawn_passenger(_safe_job_spot(pick_xz + Vector2(2.4, 0.0)))
		if game.sound: game.sound.play("orb", -9.5, 1.25)
		game.stunt_toast = "出租车派单已接取 · 前往金色光柱接乘客人!"
		game.stunt_toast_time = 3.0
		game.stunt_toast_col = Color("ffe058")
		return true
	elif idx == 1:
		# Job 2: GTA Gang Hideout Bounty Contract (3 Renegade Mechs!)
		var region_b := _region_label()
		active_job = "bounty"
		title = "街头黑帮悬赏清剿"
		timer = 90.0
		var camp_pool: Array = [
			Island.CITY + Vector2(46.0, -34.0),
			Island.CITY + Vector2(-62.0, -48.0),
			Island.SITES[0] + Vector2(36.0, -28.0),
			Island.SITES[1] + Vector2(-28.0, 34.0),
			Island.SITES[4] + Vector2(-22.0, -24.0),
		] if world.map_id == Island.MapId.PACIFIC else [
			Island.SITES[0] + Vector2(32.0, -24.0),
			Island.SITES[1] + Vector2(-28.0, 32.0),
			Island.SITES[2] + Vector2(26.0, 22.0),
			Island.SITES[3] + Vector2(-26.0, -24.0),
			Island.SITES[4] + Vector2(-22.0, -24.0),
		]
		var camp_xz := _safe_job_spot(Vector2(camp_pool[completed_count % camp_pool.size()]))
		target_xz = camp_xz
		objective = "肃清%s叛乱目标 (剩余 3 / 3)" % region_b
		_spawn_beacon(camp_xz, "ff5248")
		for bi in 3:
			var ang := float(bi) * TAU / 3.0
			var fxz := _safe_job_spot(camp_xz + Vector2(cos(ang), sin(ang)) * 5.2)
			var f: Node3D = game.duel.spawn(-4, 1 if bi == 0 else 0, fxz, false, false)
			f.hp = 68.0
			f.max_hp = 68.0
			f.visible = true
			f.set_meta("bounty_unit", true)
			_bounty_foes.append(f)
		if game.sound: game.sound.play("gong", -10.0, 0.92)
		game.stunt_toast = "治安悬赏接单 · 肃清%s 3 名叛乱目标 (+320 币)!" % region_b
		game.stunt_toast_time = 3.2
		game.stunt_toast_col = Color("ff6254")
		return true
	else:
		# Job 3: Express Medical Courier (3 Checkpoints!)
		active_job = "courier"
		title = "紧急医疗极速专递"
		timer = 55.0
		var route_i := completed_count % 3
		var raw_pts: Array[Vector2] = []
		if world.map_id != Island.MapId.PACIFIC:
			if route_i == 0: raw_pts = [Island.START + Vector2(24.0, -24.0), Island.SITES[0] + Vector2(20.0, 18.0), Island.SITES[1] + Vector2(-18.0, 22.0)]
			elif route_i == 1: raw_pts = [Island.SITES[1] + Vector2(18.0, -18.0), Island.SITES[3] + Vector2(24.0, 16.0), Island.SITES[4] + Vector2(-20.0, 18.0)]
			else: raw_pts = [Island.START + Vector2(-22.0, -28.0), Island.SITES[2] + Vector2(20.0, -20.0), Island.SITES[0] + Vector2(-18.0, 20.0)]
		elif route_i == 0:
			raw_pts = [Island.CITY + Vector2(0.0, 56.0), Island.CITY + Vector2(0.0, -32.0), Island.CITY + Vector2(42.0, -48.0)]
		elif route_i == 1:
			raw_pts = [Island.CITY + Vector2(-55.0, 22.0), Island.CITY + Vector2(55.0, 22.0), Island.CITY + Vector2(55.0, -68.0)]
		else:
			raw_pts = [Island.START + Vector2(28.0, -32.0), Island.CITY + Vector2(-18.0, 74.0), Island.CITY + Vector2(32.0, 0.0)]
		_courier_pts.clear()
		for rp in raw_pts:
			_courier_pts.append(_safe_job_spot(rp))
		target_xz = _courier_pts[0]
		objective = "高速穿越急救投递站 (1 / 3)"
		_spawn_beacon(target_xz, "5ef8c4")
		if game.sound: game.sound.play("orb", -9.5, 1.32)
		game.stunt_toast = "紧急专递开始 · 55s 内穿越 3 处青色投递站 (+260 币)!"
		game.stunt_toast_time = 3.0
		game.stunt_toast_col = Color("5ef8c4")
		return true

func _restore_prev_chassis():
	if not _prev_chassis.is_empty() and _prev_chassis != "taxi" and game and game.car and game.car.chassis_kind == "taxi":
		var custom_hex: String = String(game.progress.car_custom_paint) if (game.progress != null and _prev_chassis == "supercar") else ""
		game.car.set_chassis(_prev_chassis, custom_hex)
	_prev_chassis = ""

func _complete_mission(reward: int, heading: String, detail: String):
	var was_taxi := active_job == "taxi"
	_clear_mission_nodes()
	active_job = ""
	target_xz = Vector2.INF
	if was_taxi: _restore_prev_chassis()
	completed_count += 1
	if game and game.progress:
		game.progress.missions_done = completed_count
	var streak_bonus := mini(120, (completed_count - 1) * 20)
	var total_reward := reward + streak_bonus
	pass_banner_t = 3.8
	pass_title = heading
	pass_sub = detail + ((" · 连单奖励 +%d" % streak_bonus) if streak_bonus > 0 else "")
	pass_reward = total_reward
	# Atomically persist completed count + awarded credits together!
	game.award_credits(total_reward, heading, false)
	if game: game.save()
	if game.fx:
		var ep: Vector3 = game.car.position if game.driving else game.hero.position
		game.fx.pulse(ep + Vector3.UP * 0.9, "ffe278", 12.0, Vector3.UP)
		game.fx.burst(ep + Vector3.UP * 1.2, "68ffbe", 32, 1.8)
	if game.sound:
		game.sound.play("gong", -6.5, 1.22)
		game.sound.play("upgrade", -7.5, 1.18)

func _fail_mission(reason: String):
	var was_taxi := active_job == "taxi"
	_clear_mission_nodes()
	active_job = ""
	target_xz = Vector2.INF
	if was_taxi: _restore_prev_chassis()
	if game.sound: game.sound.play("click", -10.0, 0.65)
	game.stunt_toast = "任务超时取消 · " + reason
	game.stunt_toast_time = 2.8
	game.stunt_toast_col = Color("ff685c")

func current_waypoint() -> Vector2:
	return target_xz if not active_job.is_empty() else Vector2.INF

func _exit_tree():
	art.clear()

func tick(dt: float, eye: Vector3):
	if not game or not is_instance_valid(world): return
	visible = not game.arena.visible and not game.party.active and not game.duo.active and not (game.royale and game.royale.active)
	if not visible: return
	time += dt
	pass_banner_t = maxf(0.0, pass_banner_t - dt)
	if game.arena.visible or game.party.active or game.duo.active or (game.royale and game.royale.active):
		phone_open = false
		return
	if is_instance_valid(_beacon):
		_beacon.rotation.y += dt * 1.8
	if is_instance_valid(_passenger):
		# Negate dx/dz so -Z-facing passenger actually faces TOWARD the approaching player taxi!
		_passenger.rotation.y = atan2(_passenger.position.x - eye.x, _passenger.position.z - eye.z)
		if is_instance_valid(_pass_ap):
			_pass_ap.advance(dt)
		if is_instance_valid(_pass_skel):
			if _pass_lu >= 0: _pass_skel.set_bone_pose_rotation(_pass_lu, Quaternion.from_euler(Vector3(0.06, 0.0, 1.15)))
			if _pass_ru >= 0: _pass_skel.set_bone_pose_rotation(_pass_ru, Quaternion.from_euler(Vector3(0.25, 0.45, 0.95 + sin(time * 7.5) * 0.22)))
			if _pass_rlo >= 0: _pass_skel.set_bone_pose_rotation(_pass_rlo, Quaternion.from_euler(Vector3(0.0, 1.15 + cos(time * 7.5) * 0.22, 0.0)))
	if active_job.is_empty(): return

	timer = maxf(0.0, timer - dt)
	if timer <= 0.0:
		_fail_mission("未能按时抵达指定地点")
		return
	var p2 := Vector2(eye.x, eye.z)

	var alt_ok := (not is_instance_valid(_beacon)) or absf(eye.y - _beacon.position.y) < 6.5
	if active_job == "taxi":
		if stage == 0:
			if p2.distance_to(target_xz) < 9.0 and alt_ok:
				if not game.driving or (game.car and game.car.chassis_kind != "taxi"):
					objective = "请驾驶出租车驶入金色光柱接客"
				else:
					stage = 1
					if is_instance_valid(_passenger):
						_passenger.queue_free(); _passenger = null
					var drop_cands := [
						[Island.START + Vector2(0.0, -18.0), "风铃湾观景台" if world.map_id == Island.MapId.PACIFIC else ("赤阳绿洲营地" if world.map_id == Island.MapId.DESERT else "霜镜前哨营地")],
						[Island.SITES[1] + Vector2(16.0, 14.0), world.site_name(1)],
						[Island.SITES[3] + Vector2(-18.0, 22.0), world.site_name(3)],
						[Island.SITES[4] + Vector2(14.0, -18.0), world.site_name(4)],
					]
					var chosen_d: Array = drop_cands[0]
					var best_dist := -1.0
					for dc in drop_cands:
						var dd: float = Vector2(dc[0]).distance_to(target_xz)
						if dd >= 180.0:
							chosen_d = dc
							break
						if dd > best_dist:
							best_dist = dd; chosen_d = dc
					var drop_xz := _safe_job_spot(Vector2(chosen_d[0]))
					var drop_name := String(chosen_d[1])
					target_xz = drop_xz
					timer = maxf(timer, 50.0)
					objective = "送乘客前往「%s」下车点" % drop_name
					_spawn_beacon(drop_xz, "68ffbe")
					if game.sound: game.sound.play("orb", -9.0, 1.38)
					game.stunt_toast = "乘客已上车！全速开往「%s」!" % drop_name
					game.stunt_toast_time = 2.8
					game.stunt_toast_col = Color("ffe058")
		else:
			if p2.distance_to(target_xz) < 10.5 and alt_ok:
				if not game.driving or not game.car or game.car.chassis_kind != "taxi":
					objective = "请驾驶出租车前往下车点（按 V 召回出租车）"
				else:
					var tip := 40 if timer > 18.0 else 0
					_complete_mission(220 + tip, "出租车接单完成", "准点安全送达 · 车费 +220" + (" · 准点小费 +%d" % tip if tip > 0 else ""))
	elif active_job == "bounty":
		var alive := 0
		for bf in _bounty_foes:
			if is_instance_valid(bf) and float(bf.hp) > 0.0:
				alive += 1
		objective = "肃清%s叛乱目标 (剩余 %d / 3)" % [_region_label(), alive]
		if alive == 0:
			_complete_mission(320, "街头悬赏清剿完成", "风屿治安总局已结算全部赏金 · 声望提升")
	elif active_job == "courier":
		if p2.distance_to(target_xz) < 9.5 and alt_ok:
			stage += 1
			if stage >= _courier_pts.size():
				_complete_mission(260, "紧急医疗专递完成", "3 处医疗站点全部按时送达 · 声望提升")
			else:
				target_xz = _courier_pts[stage]
				objective = "高速穿越急救投递站 (%d / 3)" % (stage + 1)
				_spawn_beacon(target_xz, "5ef8c4")
				if game.sound: game.sound.play("orb", -9.5, 1.35 + float(stage) * 0.12)
				game.stunt_toast = "投递站 %d/3 已打卡 · 疾驰前往下一站!" % stage
				game.stunt_toast_time = 2.2
				game.stunt_toast_col = Color("5ef8c4")
