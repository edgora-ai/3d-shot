extends Node3D

const Island = preload("res://island.gd")
const Arena = preload("res://arena.gd")
const BODY_RADIUS = .32
const Avatar = preload("res://avatar.gd")
const Vehicle = preload("res://vehicle.gd")
const Encounters = preload("res://encounters.gd")
const Effects = preload("res://effects.gd")
const Sound = preload("res://sound.gd")
const Progress = preload("res://progress.gd")
const HUD = preload("res://hud.gd")
enum Mode { TITLE, PLAY, PAUSE, MAP, DOWN, WIN }
var mode := Mode.TITLE
var world := Island.new()
var arena := world.arena
var exploration: Encounters
var return_state := {}
var hero := Avatar.new()
var car := Vehicle.new()
var duel := Encounters.new()
var fx := Effects.new()
var sound := Sound.new()
var progress := Progress.new()
var camera := Camera3D.new()
var hud := HUD.new()
var shadow: Node3D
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
var aim := false
var fire := false
var hp := 100.
var stamina := 100.
var invulnerable := 0.
var recovery := 0.
var coyote := 0.
var jump_buffer := 0.
var dodge := 0.
var dodge_cooldown := 0.
var dash_dir := Vector2.UP
var exhausted := false
var footstep := 0.
var yaw := 0.
var pitch := -.131
var sensitivity := .00275
var mouse_idle := 0.
var look_ready_tick := 0
var boom := 3.88
var shake := 0.
var freeze := 0.
var red_edge := 0.
var hide_ui := false
var clock := 0.
var notice := ""
var notice_time := 0.
var region := ""
var region_time := 0.
var checkpoint_ring: Node3D
var racing := false
var gate := 0
var lap_time := 0.
var shards: Array[Node3D] = []
var goal := 0
var pin := Vector2.INF
var headless_test := false
var performance_mode := false
var follow_height := 0.
var shoulder_offset := 0.
var unstuck_cooldown := 0.

func _ready():
	progress.read()
	add_child(world)
	world.build()
	add_child(fx)
	add_child(hero)
	hero.terrain = world
	add_child(car)
	add_child(sound)
	shadow = world.art.blob(self,Vector2(1.11,.98))
	add_child(camera)
	camera.current = true
	camera.near = .053
	camera.far = 3650.
	camera.fov = 58.
	duel.prepare(self)
	for i in progress.lit: mark_lit(i)
	make_shards()
	checkpoint_ring = world.art.node(self)
	world.art.piece(checkpoint_ring,"ring",Vector3.UP*3.81,Vector3(15.,29.,12.),"6ffffa",1.88,Vector3(PI*.5,0.,0.))
	for side in [-1.,1.]:
		world.art.piece(checkpoint_ring,"gem",Vector3(6.8*side,2.,0),Vector3(.84,6.,.84),"fff184",2.23)
	checkpoint_ring.visible = false
	car.park(world,Vector2(5.68,295.45),.24)
	relocate(Island.START)
	hp = max_hp()
	hero.rotation.y = PI-.96
	hero.charm.visible = true
	hero.back.visible = true
	hero.animate(.04,0.,false,false,false,0.,0,0.,0.)
	camera.position = hero.position+Vector3(-.54,1.51,1.84)
	camera.rotation = Vector3(-.086,0,0)
	camera.fov = 43.
	reset_physics_interpolation()
	var layer := CanvasLayer.new()
	add_child(layer)
	hud.game = self
	layer.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	next_goal()
	print("Skywake | ready · terrain ",Island.EDGE*2.,"m · circuit ",roundi(world.track.get_baked_length()),"m · ",duel.foes.size()," guardians")

func max_hp() -> float:
	return 100.+floorf(progress.shards.size()/3.)*6.

func focus() -> Vector3:
	return Vector3(pos.x,altitude+1.04,pos.y)

func notify(text: String, duration := 2.8):
	notice = text
	notice_time = duration

func save():
	if progress.save()!=OK: notify("存档未能写入，请检查磁盘空间和目录权限",6.)

func switch(to: Mode):
	# Mouse capture can enqueue a large recenter event on the next frame.
	if mode!=Mode.PLAY and to==Mode.PLAY: look_ready_tick = Engine.get_physics_frames()+2
	mode = to
	keys.clear()
	if mode==Mode.PLAY and gliding and space_held: keys[KEY_SPACE] = true
	fire = false
	aim = false
	duel.reset_action()
	jump_buffer = 0.
	if not headless_test:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if mode==Mode.PLAY else Input.MOUSE_MODE_VISIBLE
	if mode!=Mode.PLAY: sound.silence()
	hud.queue_redraw()

func start():
	if mode==Mode.TITLE:
		if progress.checkpoint>=0: travel(progress.checkpoint)
		else: relocate(Island.START)
	switch(Mode.PLAY)
	region_time = 3.9
	region = world.region(pos)
	sound.play("gong",-11.,1.12)

func clear_battle():
	duel.clear_shots()
	for bot in duel.foes+duel.allies: bot.queue_free()
	fx.clear()

func battle(id: Arena.Match):
	if driving:
		notify("停稳后按 E 下车，再进入机器人对战")
		return
	if mode==Mode.TITLE: start()
	if arena.visible: clear_battle()
	else:
		return_state = {"pos":pos,"altitude":altitude,"vertical":vertical,"grounded":grounded,"hp":hp,
			"stamina":stamina,"yaw":yaw,"pitch":pitch,"look":hero.rotation.y,"slot":hero.selected,"phase":hero.phase,
			"hour":world.hour,"hide_ui":hide_ui,"recovery":recovery,"clock":clock,
			"velocity":velocity,"swimming":swimming,"gliding":gliding,"exhausted":exhausted,
			"dodge_cooldown":dodge_cooldown,"invulnerable":invulnerable}
		exploration = duel
		exploration.clear_shots()
		for bot in exploration.foes: bot.visible = false
		for shard in shards: shard.visible = false
		car.visible = false
		fx.clear()
	arena.reset(id)
	world.set_hour(16.9)
	duel = Encounters.new()
	duel.prepare(self)
	relocate(Arena.START)
	pitch = -.045
	hero.equip(3)
	hp = max_hp()
	recovery = 0.
	invulnerable = 1.5
	hide_ui = false
	notice_time = 0.
	region_time = 0.
	arena.spawn_wave(self)
	resume_after_transfer()

func resume_after_transfer():
	# A frame can render between the transfer input and the next physics tick.
	place_hero(world.footing(pos,BODY_RADIUS))
	hero.animate(1./Engine.physics_ticks_per_second,velocity.length(),not grounded,gliding,false,0.,0,0.,0.)
	camera_step(0.,true)
	switch(Mode.PLAY)

func leave_battle():
	clear_battle()
	arena.visible = false
	duel = exploration
	exploration = null
	world.set_hour(return_state.hour)
	car.visible = true
	for i in shards.size(): shards[i].visible = i not in progress.shards
	relocate(return_state.pos)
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
	dodge_cooldown = return_state.dodge_cooldown
	invulnerable = maxf(1.25,return_state.invulnerable)
	for bot in duel.foes: bot.visible = bot.flat().distance_to(pos)<190.
	return_state.clear()
	resume_after_transfer()
	notify("已返回自由探索")

func unstuck():
	if driving or arena.visible or unstuck_cooldown>0.: return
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
		space_held = false
		if mode==Mode.PLAY: switch(Mode.PAUSE)

func _input(event: InputEvent):
	if not is_node_ready(): return
	if event is InputEventMouseMotion and mode==Mode.PLAY:
		if Engine.get_physics_frames()<look_ready_tick: return
		var look_delta: Vector2 = event.screen_relative*sensitivity*(.61 if aim else 1.)
		yaw = wrapf(yaw-look_delta.x,-PI,PI)
		pitch = clampf(pitch-look_delta.y,-1.16,.71)
		mouse_idle = 0.
	elif event is InputEventMouseButton:
		if mode==Mode.MAP and event.pressed:
			if event.button_index==MOUSE_BUTTON_LEFT: hud.pick(event.position)
			elif event.button_index==MOUSE_BUTTON_RIGHT: pin = Vector2.INF
			return
		if mode!=Mode.PLAY:
			if event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
				if mode==Mode.TITLE:
					for i in Arena.KEYS.size():
						if hud.battle_rect(i).has_point(event.position):
							battle(i)
							return
				confirm()
			return
		if event.button_index==MOUSE_BUTTON_LEFT:
			fire = event.pressed
			if fire: duel.pressed = true
			else: duel.released = true
		if event.button_index==MOUSE_BUTTON_RIGHT: aim = event.pressed and not driving
		if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_UP]:
			equip(posmod(hero.selected+(1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1),6))
	elif event is InputEventKey and not event.echo:
		var key: Key = event.physical_keycode if event.physical_keycode else event.keycode
		if key==KEY_SPACE: space_held = event.pressed
		if not event.pressed:
			keys.erase(key)
			return
		if key==KEY_F11:
			var full := DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_FULLSCREEN
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
			return
		if key==KEY_N:
			sound.muted = not sound.muted
			sound.silence()
			notify("声音已关闭" if sound.muted else "声音已开启")
			return
		if key in [KEY_EQUAL,KEY_MINUS]:
			sensitivity = clampf(sensitivity+(.00025 if key==KEY_EQUAL else -.00025),.001,.006)
			notify("视角灵敏度  %d" % roundi(sensitivity*4000.))
			return
		if key==KEY_L:
			performance_mode = not performance_mode
			get_viewport().scaling_3d_scale = .72 if performance_mode else 1.
			get_viewport().msaa_3d = Viewport.MSAA_DISABLED if performance_mode else Viewport.MSAA_2X
			world.set_detail(performance_mode)
			notify("流畅模式" if performance_mode else "清晰模式",1.8)
			return
		if arena.visible:
			if key==KEY_TAB or (mode in [Mode.DOWN,Mode.WIN] and key==KEY_ESCAPE):
				leave_battle()
				return
			if key in [KEY_M,KEY_E,KEY_R,KEY_V,KEY_C,KEY_T,KEY_U]: return
		elif mode in [Mode.TITLE,Mode.PLAY,Mode.PAUSE] and key in Arena.KEYS:
			battle(Arena.KEYS.find(key))
			return
		if mode==Mode.TITLE and key in [KEY_W,KEY_A,KEY_S,KEY_D]: start()
		if mode!=Mode.PLAY:
			if key in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]: confirm()
			elif key==KEY_ESCAPE and mode==Mode.TITLE: get_tree().quit()
			elif key in [KEY_ESCAPE,KEY_M,KEY_F1] and mode in [Mode.MAP,Mode.PAUSE]: switch(Mode.PLAY)
			elif mode==Mode.MAP and key==KEY_HOME: travel(-1)
			elif mode==Mode.PAUSE and key==KEY_X: get_tree().quit()
			return
		keys[key] = event.pressed
		match key:
			KEY_ESCAPE,KEY_F1: switch(Mode.PAUSE)
			KEY_M: switch(Mode.MAP)
			KEY_H: hide_ui = not hide_ui
			KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6: equip(key-KEY_1)
			KEY_SPACE: jump_buffer = .15
			KEY_Q: dash()
			KEY_U: unstuck()
			KEY_F: duel.wind_break()
			KEY_E: interact()
			KEY_V: call_car()
			KEY_R: rally()
			KEY_C: car.repaint()
			KEY_T:
				world.set_hour(world.hour+4.)
				notify("时光流转  ·  %02d:%02d" % [floori(world.hour),int(fmod(world.hour,1.)*60.)])

func confirm():
	if arena.visible and mode in [Mode.DOWN,Mode.WIN]:
		battle(arena.match_id)
		return
	match mode:
		Mode.TITLE: start()
		Mode.DOWN:
			hp = max_hp()
			travel(progress.checkpoint)
			invulnerable = 4.
		Mode.WIN,Mode.PAUSE,Mode.MAP: switch(Mode.PLAY)

func equip(id: int):
	if driving: return
	duel.reset_action()
	duel.cooldown = minf(.14,duel.cooldown)
	hero.equip(id)
	sound.play("click",-16.,1.+.094*id)

func axis(negative: Key, positive: Key) -> float:
	return float(keys.has(positive))-float(keys.has(negative))

func wish() -> Vector2:
	return Vector2(axis(KEY_A,KEY_D),axis(KEY_W,KEY_S)).normalized().rotated(-yaw)

func dash():
	if driving or swimming or dodge_cooldown>0. or stamina<19.: return
	dash_dir = wish() if wish().length_squared()>.1 else Vector2.UP.rotated(-yaw)
	dodge = .242
	dodge_cooldown = .57
	invulnerable = .342
	stamina -= 19.
	duel.reset_action()
	fx.pulse(focus(),"59f8ff",2.8,Vector3(dash_dir.x,0.,dash_dir.y))
	sound.play("dash",-12.)

func hurt(amount: float):
	if invulnerable>0. or mode!=Mode.PLAY: return
	hp = maxf(0.,hp-amount*(.4 if driving else 1.))
	invulnerable = .71
	recovery = 6.
	red_edge = .48
	shake = .21
	sound.play("hit",-8.,.63)
	if hp<=0.: switch(Mode.DOWN)

func safe_spot(center: Vector2, radius: float, offset: float) -> Vector2:
	for i in 36:
		var p := center+Vector2.from_angle(i*2.4)*(offset+floorf(i/8.)*1.83)
		if not world.blocked(p,world.height(p),radius) and world.height(p)>Island.SEA and world.slope(p).y>.81: return p
	return Vector2.INF

func call_car():
	if driving or racing: return
	var parking := safe_spot(pos,1.84,4.2)
	if not parking.is_finite():
		notify("附近没有平坦的停车位置")
		return
	car.park(world,parking,yaw)
	fx.pulse(car.position+Vector3.UP*.43,"55ecff",6.)
	sound.play("orb",-14.,.71)
	notify("赤隼已就位  ·  按 E 上车")

func can_light() -> int:
	for i in Island.SITES.size():
		if i in progress.lit or (i==5 and progress.lit.size()<5): continue
		if pos.distance_to(Island.SITES[i])<9. and duel.remaining(i)==0: return i
	return -1

func interact():
	if driving:
		if absf(car.speed)>7.:
			notify("按住空格刹车，停稳后下车")
			return
		var spot := safe_spot(pos,.37,2.9)
		if spot.is_finite():
			car.park(world,pos,car.yaw)
			relocate(spot)
			yaw = car.yaw
		else: notify("车门被挡住了，换个地方停车")
		return
	var id := can_light()
	if id>=0:
		progress.lit.append(id)
		progress.checkpoint = id
		hp = max_hp()
		mark_lit(id)
		if progress.lit.size()==5: duel.boss()
		next_goal()
		pin = Vector2.INF
		fx.burst(world.point(Island.SITES[id],4.),"5dfff0",57,2.5)
		fx.pulse(world.point(Island.SITES[id],.63),"5dfff0",26.)
		sound.play("gong",-7.)
		notify(Island.NAMES[id]+" 已点亮  ·  传送点已解锁",4.)
		save()
		if id==5: switch(Mode.WIN)
	elif car.position.distance_to(hero.position)<9.5:
		driving = true
		hero.visible = false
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
	else: notify("按 V 在身边召唤跑车")

func mark_lit(id: int):
	var b := world.beacons[id]
	for child in b.get_children(): child.material_override = world.art.paint("61ffed",1.48)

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
	if arena.visible: return Vector2.INF
	if racing: return world.gates[gate]
	if pin.is_finite(): return pin
	return Island.SITES[goal] if goal>=0 else Vector2.INF

func make_shards():
	for i in 24:
		var p := world.track.sample_baked((i+.38)*world.track.get_baked_length()/24.)
		var n := world.art.node(self,world.point(p,1.34))
		world.art.piece(n,"gem",Vector3.ZERO,Vector3(.6,1.28,.63),"89fdfa",1.71)
		world.art.piece(n,"ring",Vector3.ZERO,Vector3.ONE*1.42,"fff195",.84,Vector3(.62,0.,.27))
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
			notify("拾取风晶  %02d / 24    ·    攻击提升" % progress.shards.size())
			save()

func relocate(p: Vector2):
	pos = p
	var floor_y := world.footing(pos,BODY_RADIUS)
	altitude = maxf(floor_y,Island.SEA)
	vertical = 0.
	velocity = Vector2.ZERO
	hero.reset_pose()
	dodge_cooldown = 0.
	exhausted = false
	grounded = altitude<=floor_y+.01
	jump_buffer = 0.
	coyote = 0.
	aim = false
	fire = false
	freeze = 0.
	shake = 0.
	red_edge = 0.
	driving = false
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
	car.park(world,Island.ROUTE[0],0.)
	pos = car.flat()
	altitude = car.position.y
	car.juice = 100.
	gate = 0
	lap_time = 0.
	racing = driving
	yaw = 0.
	pitch = -.203
	show_gate()
	camera_step(0.,true)
	sound.play("gong",-11.)
	notify("环岛计时赛  ·  驶过全部 30 道光门")

func show_gate():
	checkpoint_ring.visible = racing
	var p := world.gates[gate]
	var ahead := world.track.sample_baked(fposmod((gate+1)*world.track.get_baked_length()/30.+2.,world.track.get_baked_length()))
	var dir := p.direction_to(ahead)
	checkpoint_ring.position = world.point(p)
	checkpoint_ring.rotation.y = atan2(dir.x,dir.y)

func stop_rally():
	racing = false
	checkpoint_ring.visible = false

func ride(dt: float):
	var crash := car.drive(dt,axis(KEY_S,KEY_W),axis(KEY_A,KEY_D),keys.has(KEY_SPACE),keys.has(KEY_SHIFT),world)
	pos = car.flat()
	altitude = car.position.y
	if crash>6.:
		shake = minf(.37,.014*crash)
		fx.burst(focus(),"ffbc5a",13,1.41)
		sound.play("break",-13.)
	if car.drifting and Engine.get_physics_frames()%4==0: fx.burst(car.position+car.basis.z*1.81,"ffda85",3,.53)
	if racing:
		lap_time += dt
		if pos.distance_to(world.gates[gate])<8.1:
			fx.pulse(focus(),"82fff6",9.5)
			sound.play("orb",-12.)
			car.juice = minf(100.,car.juice+9.)
			gate += 1
			if gate>=world.gates.size():
				stop_rally()
				if progress.best<=0. or lap_time<progress.best: progress.best = lap_time
				notify("环岛完赛  %.2f 秒    ·    个人最佳  %.2f 秒" % [lap_time,progress.best],6.)
				save()
			else: show_gate()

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
	dodge = maxf(0.,dodge-dt)
	dodge_cooldown = maxf(0.,dodge_cooldown-dt)
	jump_buffer = maxf(0.,jump_buffer-dt)
	coyote = .122 if grounded else maxf(0.,coyote-dt)
	if jump_buffer>0. and coyote>0. and not swimming:
		vertical = 9.43
		grounded = false
		coyote = 0.
		jump_buffer = 0.
		sound.play("leap",-16.)
		fx.pulse(hero.position+Vector3.UP*.17,"d2ffda",1.53)
	gliding = not grounded and keys.has(KEY_SPACE) and vertical<0. and stamina>0. and not swimming and not exhausted
	var speed := 11.8 if running else (4.36 if aim else 6.76)
	if swimming: speed = 5.6
	if gliding: speed = 14.68
	if gliding and input==Vector2.ZERO: input = Vector2.UP.rotated(-yaw)
	var response := 59. if grounded else 24.
	if input==Vector2.ZERO and grounded: response = 74.
	velocity = velocity.move_toward(input*speed,response*dt)
	if dodge>0.:
		velocity = dash_dir*(12.+dodge*41.)
		if Engine.get_physics_frames()%3==0: fx.burst(focus(),"58fff1",3,.48)
	var previous := pos
	var step_up := minf(.33,velocity.length()*dt*1.1+.002) if grounded else .035
	pos = world.slide(pos,velocity*dt,altitude+step_up,BODY_RADIUS)
	velocity = (pos-previous)/dt
	if gliding or (running and grounded and velocity.length_squared()>1.): stamina = maxf(0.,stamina-dt*(7. if gliding else 11.6))
	elif dodge<=0.: stamina = minf(100.,stamina+dt*17.8)
	if stamina<=0. or stamina>23.: exhausted = stamina<=0.
	var land := world.footing(pos,BODY_RADIUS)
	var support := maxf(land,Island.SEA-.81)
	vertical -= dt*24.
	if gliding: vertical = maxf(vertical,-1.84)
	altitude += vertical*dt
	var on_floor := altitude<=support or (grounded and altitude-support<.48)
	if on_floor:
		if not grounded and vertical< -6.:
			hero.landing = minf(1.,-vertical/13.)
			fx.burst(Vector3(pos.x,support+.18,pos.y),"fbd989",8,.47)
			sound.play("step",-11.)
			shake = .047
		altitude = support
		vertical = 0.
		gliding = false
	grounded = on_floor
	swimming = land<Island.SEA-.57 and altitude<Island.SEA-.42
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
			if swimming: fx.pulse(Vector3(pos.x,Island.SEA+.08,pos.y),"cfecff",2.1)

func camera_step(dt: float, snap := false):
	var blend := 1. if snap else 1.-exp(-dt*14.4)
	mouse_idle += dt
	if driving and mouse_idle>.84 and absf(car.speed)>2.:
		yaw = lerp_angle(yaw,car.yaw,1.-exp(-dt*5.93))
		var forward := -car.basis.z
		var target_pitch := -.206+asin(clampf(forward.y,-.52,.51))*.76
		pitch = lerpf(pitch,target_pitch,1.-exp(-dt*5.))
	var shoulder := .64 if not driving else 0.
	var distance := 3.88
	var fov := 55.
	if driving:
		distance = 7.8+absf(car.speed)*.019
		fov = 61.+absf(car.speed)*.144+(6.5 if car.boosting else 0.)
	elif aim:
		distance = 2.38
		shoulder = .71
		fov = 33. if hero.selected==5 else 44.
	elif gliding:
		distance = 6.1
		fov = 69.
	elif duel.tempest>0.:
		distance = 7.28
		fov = 74.
	elif duel.danger and hero.selected in [0,2]:
		distance = 5.43
		shoulder = 1.06
		fov = 65.
	else: fov += clampf(velocity.length()-.7,0.,13.)*.53
	var rot := Basis.from_euler(Vector3(pitch,yaw,0.))
	var height := altitude+(2.28 if driving else (1.55 if aim else 1.59))
	follow_height = lerpf(follow_height,height,blend) if grounded and not driving else height
	shoulder_offset = lerpf(shoulder_offset,shoulder,blend)
	var anchor := Vector3(pos.x,follow_height,pos.y)
	var side := rot.x*shoulder_offset
	if world.blocked(pos+Vector2(side.x,side.z),anchor.y,.12): side = Vector3.ZERO
	anchor += side
	var allowed := lerpf(boom,distance,blend)
	var d := .28
	while d<allowed+.25:
		var test := anchor+rot.z*d
		var p := Vector2(test.x,test.z)
		if test.y<maxf(Island.SEA,world.height(p))+.24 or world.blocked(p,test.y,.23):
			allowed = maxf(.26,d-.29)
			break
		d += .215
	boom = allowed
	camera.position = anchor+rot.z*boom
	camera.rotation = Vector3(pitch,yaw,-car.slip*.083 if driving else 0.)
	camera.fov = lerpf(camera.fov,fov,blend)
	if shake>.001:
		camera.position += rot*Vector3(randf_range(-shake,shake),randf_range(-shake,shake),0.)
		shake *= exp(-16.*dt)
	if not driving: hero.visible = boom>.91
	if snap:
		camera.reset_physics_interpolation()
		hero.reset_physics_interpolation()
		car.reset_physics_interpolation()
		shadow.reset_physics_interpolation()

func _physics_process(dt: float):
	if mode!=Mode.PLAY:
		if mode==Mode.TITLE:
			world.tick(dt*.5)
			hero.animate(dt,0.,false,false,false,0.,0,0.,0.)
		hud.queue_redraw()
		return
	if freeze>0.:
		freeze = maxf(0.,freeze-dt)
		return
	clock += dt
	world.tick(dt)
	invulnerable = maxf(0.,invulnerable-dt)
	recovery = maxf(0.,recovery-dt)
	red_edge = maxf(0.,red_edge-dt)
	notice_time = maxf(0.,notice_time-dt)
	region_time = maxf(0.,region_time-dt)
	if driving: ride(dt)
	else: walk(dt)
	car.illumination(world.light_level)
	camera_step(dt)
	duel.tick(dt)
	if mode!=Mode.PLAY:
		sound.silence()
		return
	if not driving: hero.animate(dt,hero.motion.length(),not grounded,gliding,aim,duel.attack,duel.combo,dodge*4.,duel.charge)
	if not arena.visible: collect(dt)
	fx.tick(dt)
	sound.tick(dt,absf(car.speed) if driving else velocity.length(),driving,duel.danger)
	if arena.visible:
		hud.queue_redraw()
		return
	unstuck_cooldown = maxf(0.,unstuck_cooldown-dt)
	if not duel.danger and recovery<=0.: hp = minf(max_hp(),hp+dt*3.45)
	if pin.is_finite() and pos.distance_to(pin)<6.: pin = Vector2.INF
	var place := world.region(pos)
	if place!=region and region_time<=0.:
		region = place
		region_time = 3.6
	if Engine.get_physics_frames()%30==0: next_goal()
	hud.queue_redraw()
