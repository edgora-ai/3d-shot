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
const Encounters = preload("res://encounters.gd")
const Effects = preload("res://effects.gd")
const Sound = preload("res://sound.gd")
const Progress = preload("res://progress.gd")
const HUD = preload("res://hud.gd")
enum Mode { TITLE, PLAY, PAUSE, MAP, DOWN, WIN, LOBBY, PARTY, STUDIO }
var mode := Mode.TITLE
var before_lobby := Mode.TITLE
var duo: Duo
var party := Party.new()
var world := Island.new()
var arena := world.arena
var exploration: Encounters
var return_state := {}
var hero: Avatar
var car: Vehicle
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
var queued_dash := Vector2.ZERO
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
var reduced_motion := false
var freeze := 0.
var red_edge := 0.
var hit_from := Vector2.ZERO
var hide_ui := false
var clock := 0.
var notice := ""
var notice_time := 0.
var notice_mode := Mode.PLAY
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
	get_viewport().size_changed.connect(frame_studio)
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
	portrait()
	camera.position = hero.position+Vector3(-.54,1.51,1.84)
	camera.rotation = Vector3(-.086,0,0)
	camera.fov = 43.
	reset_physics_interpolation()
	var layer := CanvasLayer.new()
	add_child(layer)
	hud.game = self
	layer.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	duo.name = "Duo"
	add_child(duo)
	add_child(party)
	next_goal()
	if progress.read_error!=OK: notify("原存档无法读取，本次不覆盖存档",6.)
	elif preferences_error!=OK: notify("原设置无法读取，更改仅本次有效",6.)
	print("Skywake | ready · terrain ",Island.EDGE*2.,"m · circuit ",roundi(world.track.get_baked_length()),"m · ",duel.foes.size()," guardians")

func portrait():
	hero.rotation.y = PI-.96
	hero.charm.visible = true
	hero.back.visible = true
	hero.animate(.04,0.,false,false,false,0.,0,0.,0.)
	hero.reset_physics_interpolation()

func change_runner():
	rebuild_runner(1-hero.runner,hero.outfit,hero.finish)
	remember("runner",hero.runner)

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
		camera.position = hero.position+Vector3(-.54,1.51,1.84)
		camera.rotation = Vector3(-.086,0,0)
		camera.fov = 43.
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

func save():
	if party.active: return
	if progress.read_error!=OK: notify("原存档无法读取，已停止自动保存以保护原文件",6.)
	elif progress.save()!=OK: notify("存档未能写入，请检查磁盘空间和目录权限",6.)

func set_quality(fast: bool):
	performance_mode = fast
	get_viewport().scaling_3d_scale = .72 if fast else 1.
	get_viewport().msaa_3d = Viewport.MSAA_DISABLED if fast else Viewport.MSAA_2X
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
	if mode==Mode.LOBBY:
		lobby_input(event)
		return
	var respawning := party.active and party.field.local.hp<=0.
	if event is InputEventMouseMotion and mode==Mode.PLAY:
		if Engine.get_physics_frames()<look_ready_tick: return
		var look_delta: Vector2 = event.screen_relative*sensitivity*(.61 if aim else 1.)
		if look_delta.is_zero_approx(): return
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
				if mode==Mode.TITLE:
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
		if event.button_index==MOUSE_BUTTON_LEFT:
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
		if mode==Mode.TITLE and key==KEY_Y:
			open_studio()
			return
		if key in [KEY_O,KEY_I] and not party.active and not arena.visible and mode in [Mode.TITLE,Mode.PLAY]:
			open_lobby(key==KEY_I)
			return
		if key in [KEY_F2,KEY_F3] and not arena.visible and not party.active and mode in [Mode.TITLE,Mode.PLAY]:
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
			elif mode==Mode.PAUSE and key==KEY_X: get_tree().quit()
			return
		if key in [KEY_W,KEY_A,KEY_S,KEY_D,KEY_SHIFT,KEY_SPACE]: keys[key] = true
		match key:
			KEY_ESCAPE,KEY_F1: pause_game(true)
			KEY_M: switch(Mode.MAP)
			KEY_H: hide_ui = not hide_ui
			KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6,KEY_7,KEY_8: equip(key-KEY_1)
			KEY_SPACE: jump_buffer = Motor.JUMP_BUFFER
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

func equip(id: int):
	if driving or id==hero.selected: return
	if party.active: party.edges &= ~(Pilot.PRESS|Pilot.RELEASE)
	duel.reset_action()
	duel.cooldown = minf(.14,duel.cooldown)
	hero.equip(id)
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

func hurt(amount: float, incoming := Vector2.ZERO):
	if invulnerable>0. or mode!=Mode.PLAY or duel.ward_remaining(hero.position)>0.: return
	hp = maxf(0.,hp-amount*(.4 if driving else 1.))
	invulnerable = .71
	recovery = 6.
	red_edge = .7
	hit_from = incoming.normalized()
	shake = .21
	sound.play("hit",-8.,.63)
	if hp<=0.: switch(Mode.DOWN)

func damage_bearing() -> Vector2:
	return hit_from.rotated(yaw) if red_edge>0. else Vector2.ZERO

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
			camera_step(0.,true)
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
		queued_dash = Vector2.ZERO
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
	if duo.active and is_instance_valid(duo.trial): return duo.trial.destination()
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
	jump_buffer = 0.
	coyote = 0.
	aim = false
	fire = false
	freeze = 0.
	shake = 0.
	red_edge = 0.
	hit_from = Vector2.ZERO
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

func ride(dt: float):
	var previous := car.flat()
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
				notify("环岛完赛  "+clock_text(lap_time)+"    ·    "+result,6.)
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
	var land := Motor.advance(self,world,dt,input,running,keys.has(KEY_SPACE))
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
			if swimming: fx.pulse(Vector3(pos.x,Island.SEA+.08,pos.y),"cfecff",2.1)

func camera_blocked(eye: Vector3) -> bool:
	var flat := Vector2(eye.x,eye.z)
	return eye.y<maxf(Island.SEA,world.height(flat))+.24 or world.blocked(flat,eye.y-.12,CAMERA_RADIUS)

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
		if not driving and clearance<=.91: hero.visible = false
		pose.basis = rotation_now*Basis(Vector3.BACK,pose.basis.get_euler().z)
	camera.transform = pose
	camera.fov = lerpf(zoom_from,zoom_to,weight)

func camera_step(dt: float, snap := false):
	var blend := 1. if snap else 1.-exp(-dt*14.4)
	mouse_idle += dt
	if driving and mouse_idle>.84 and absf(car.speed)>2.:
		var follow := smoothstep(.84,1.21,mouse_idle)*smoothstep(2.,6.,absf(car.speed))
		var recenter := wrapf(car.yaw-yaw,-PI,PI)*(1.-exp(-dt*5.93*follow))
		yaw = wrapf(yaw+clampf(recenter,-4.6*dt,4.6*dt),-PI,PI)
		var forward := -car.basis.z
		var target_pitch := -.206+asin(clampf(forward.y,-.52,.51))*.76
		pitch = lerpf(pitch,target_pitch,1.-exp(-dt*5.*follow))
	var shoulder := .64 if not driving else 0.
	var distance := 3.88
	var fov := 55.
	if driving:
		distance = 8.4 if reduced_motion else 7.8+absf(car.speed)*.019
		fov = 65. if reduced_motion else 61.+absf(car.speed)*.144+(6.5 if car.boosting else 0.)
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
	elif not reduced_motion: fov += clampf(velocity.length()-.7,0.,13.)*.53
	if reduced_motion and not driving and not aim: fov = 55.
	var rot := Basis.from_euler(Vector3(pitch,yaw,0.))
	var height := altitude+(2.28 if driving else (1.55 if aim else 1.59))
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
	camera.rotation = Vector3(pitch,yaw,-car.slip*.083 if driving and not reduced_motion else 0.)
	zoom_from = fov if snap else zoom_to
	zoom_to = lerpf(zoom_from,fov,blend)
	camera.fov = zoom_to
	if reduced_motion: shake = 0.
	elif shake>.001:
		var shaken := camera.position+rot*Vector3(sin(clock*59.)*.72,cos(clock*77.)*.84,0.)*shake
		if not camera_blocked(shaken): camera.position = shaken
		shake *= exp(-16.*dt)
	view_tick = Engine.get_physics_frames()
	view_from = camera.transform if snap else view_to
	view_to = camera.transform
	world.update_cover(Vector2(camera.position.x,camera.position.z))
	if not driving: hero.visible = boom>(.91 if snap or hero.visible else 1.1)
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
			hero.rotation.y = preview_yaw
			hero.animate(dt,0.,false,false,true,0.,0,0.,0.)
			frame_studio(dt)
		elif mode==Mode.TITLE:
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
	fx.tick(dt,hero if gliding and not reduced_motion else null)
	sound.tick(dt,absf(car.speed) if driving else velocity.length(),driving,duel.danger)
	if arena.visible:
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
