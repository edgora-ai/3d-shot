class_name CSStandaloneHost
extends Node3D
## Standalone CS 5v5 Host Scene Controller (games/cs_defusal/cs_main.tscn)
## Boots Counter-Strike 5v5 directly using ONLY Layer 1 (core/) + Layer 2 (platform/) + Layer 3 (cs_defusal/)
## with ZERO 67 km^2 open-world terrain/story/ecology/vehicle loading!

const SoundMod = preload("res://sound.gd")
const EffectsMod = preload("res://effects.gd")
const ProgressMod = preload("res://progress.gd")
const MobileTouchHUDMod = preload("res://platform/input/mobile_touch_hud.gd")
const PlatDrawer = preload("res://platform/input/touch_settings_drawer.gd")

enum Mode { TITLE, PLAY, PAUSE, GALLERY, DUO, PARTY, MAP, STORY, SHOP }

const FPS_CAPS := [30, 60, 90, 120]
const RENDER_SCALES := [0.65, 0.75, 0.85, 1.0]
const DASH_COOLDOWN := 0.70
const DASH_COST := 22.0

var mode: int = Mode.PLAY
var headless_test := false
var mobile_ui := false
var hide_ui := false
var sensitivity := 11.0 / 4000.0
var notice := ""
var notice_time := 0.0
var red_edge := 0.0
var fps_cap_idx := 1
var render_scale_idx := -1
var keys := {}
var touch_move := Vector2.ZERO
var touch_throttle := 0.0
var touch_fire_held := false
var touch_sprint := false
var driving := false
var boating := false
var swimming := false
var climbing := false
var gliding := false
var grounded := true
var crouching := false
var prone := false
var photo_mode := false
var wheel_open := false
var npc_menu := {}
var dodge_cooldown := 0.0
var counter_ready := 0.0
var stamina := 100.0
var hp := 100.0
var aim := false
var fire := false
var yaw := 0.0
var pitch := 0.0
var pos := Vector2.ZERO
var altitude := 0.0
var look_tick := 0
var mouse_idle := 0.0
var preview_drag := false
var _pause_hover_dirty := false
var _lifecycle := PlatformAppLifecycle.new()

var sound: Node
var fx: Node3D
var progress: RefCounted
var preferences := ConfigFile.new()
var preferences_error: Error = OK
var settings_saved := true
var hud: CSStandaloneHUD
var mobile_hud: Control
var cs_mode: CSDefusal
var cs_net: CSNet
var world: Node3D
var _canvas: CanvasLayer
var _mobile_canvas: CanvasLayer


class StandaloneEnvRig extends Node3D:
	var env: Environment
	var sun: DirectionalLight3D

	func _init() -> void:
		name = "CSStandaloneEnv"
		env = Environment.new()
		var sky := Sky.new()
		var smat := ProceduralSkyMaterial.new()
		smat.sky_top_color = Color(0.22, 0.48, 0.84)
		smat.sky_horizon_color = Color(0.76, 0.86, 0.96)
		smat.ground_bottom_color = Color(0.32, 0.28, 0.24)
		smat.ground_horizon_color = Color(0.68, 0.64, 0.58)
		sky.sky_material = smat
		env.background_mode = Environment.BG_SKY
		env.sky = sky
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		env.ambient_light_energy = 0.55
		env.tonemap_mode = Environment.TONE_MAPPER_ACES
		var we := WorldEnvironment.new()
		we.environment = env
		add_child(we)
		sun = DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-42.0, 32.0, 0.0)
		sun.light_energy = 1.45
		sun.light_color = Color(1.0, 0.95, 0.86)
		sun.shadow_enabled = RenderingServer.get_current_rendering_method() != "gl_compatibility"
		add_child(sun)


func _ready() -> void:
	var args := Array(OS.get_cmdline_args()) + Array(OS.get_cmdline_user_args())
	var is_touch_dev := OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()
	mobile_ui = mobile_ui or ("--mobile-ui" in args) or (is_touch_dev and not ("--no-mobile-ui" in args))
	if DisplayServer.get_name() == "headless":
		headless_test = true
	if not headless_test and (OS.has_feature("mobile") or mobile_ui):
		PlatformAppLifecycle.apply_mobile_boot_defaults(true)

	progress = ProgressMod.new()
	progress.read()
	sound = SoundMod.new()
	add_child(sound)
	fx = EffectsMod.new()
	add_child(fx)
	world = StandaloneEnvRig.new()
	add_child(world)
	load_preferences()

	cs_mode = CSDefusal.new()
	cs_mode.name = "CSDefusal"
	add_child(cs_mode)

	cs_net = CSNet.new()
	cs_net.name = "CSNet"
	add_child(cs_net)
	cs_net.bind_match(cs_mode)

	_canvas = CanvasLayer.new()
	_canvas.layer = 10
	add_child(_canvas)
	hud = CSStandaloneHUD.new()
	hud.cs_mode = cs_mode
	hud.host = self
	_canvas.add_child(hud)

	if not headless_test or mobile_ui:
		_mobile_canvas = CanvasLayer.new()
		_mobile_canvas.layer = 20
		add_child(_mobile_canvas)
		mobile_hud = MobileTouchHUDMod.new()
		mobile_hud.game = self
		_mobile_canvas.add_child(mobile_hud)

	var cli_map := ""
	var cli_team := -1
	var cli_host_port := -1
	var cli_join := ""
	for a in args:
		var s := String(a)
		if s.begins_with("--map="): cli_map = s.substr(6)
		elif s == "--team=ct": cli_team = CoreDefusalRules.Team.CT
		elif s == "--team=t": cli_team = CoreDefusalRules.Team.T
		elif s == "--host": cli_host_port = CSNet.DEFAULT_PORT
		elif s.begins_with("--host="): cli_host_port = int(s.substr(7))
		elif s.begins_with("--join="): cli_join = s.substr(7)

	cs_mode.start(self, cli_team, -1, cli_map)
	if cli_host_port > 0:
		cs_net.host_room(cli_host_port)
	elif not cli_join.is_empty():
		var parts := cli_join.split(":")
		var port := int(parts[1]) if parts.size() >= 2 else CSNet.DEFAULT_PORT
		cs_net.join_room(parts[0], port)


func _notification(what: int) -> void:
	_lifecycle.handle_notification(self, what)


func release_controls() -> void:
	keys.clear()
	touch_move = Vector2.ZERO
	touch_fire_held = false
	touch_sprint = false
	if is_instance_valid(mobile_hud):
		mobile_hud.reset_touches()
	if cs_mode:
		cs_mode._action_hold = false
		cs_mode.scoreboard_open = false


func _exit_tree() -> void:
	if cs_net and cs_net.is_active():
		cs_net.close_room()
	CSDefusal.clear_caches()
	CSHudLayer.clear_caches()
	if is_instance_valid(world):
		for ch in world.get_children():
			if ch is WorldEnvironment:
				var we := ch as WorldEnvironment
				if we.environment:
					we.environment.sky = null
				we.environment = null
		if "env" in world and world.env != null:
			world.env.sky = null
			world.env = null


func _physics_process(dt: float) -> void:
	notice_time = maxf(0.0, notice_time - dt)
	red_edge = maxf(0.0, red_edge - dt * 1.9)
	if cs_net and (cs_net.is_active() or cs_net.discovering):
		cs_net.tick(dt)
	var lan_live: bool = cs_net != null and cs_net.is_active()
	if cs_mode and cs_mode.active and (mode == Mode.PLAY or lan_live):
		cs_mode.tick(dt)
		if fx and is_instance_valid(fx):
			var floor_y := float((cs_mode.map_data.get("origin", Vector3.ZERO) as Vector3).y)
			fx.tick(dt, null, null, sound, floor_y)
		if Engine.get_physics_frames() % 2 == 0 or cs_mode.consume_hud_dirty():
			hud.queue_redraw()


func _process(dt: float) -> void:
	if mode == Mode.PAUSE and _pause_hover_dirty:
		_pause_hover_dirty = false
		if is_instance_valid(hud): hud.queue_redraw()
	if cs_mode and cs_mode.active and mode == Mode.PLAY:
		cs_mode.render_sync(dt)


func route_input(event: InputEvent) -> void:
	_route_core_input(event)


func _input(event: InputEvent) -> void:
	if mode == Mode.PAUSE:
		if event is InputEventKey:
			var ek_p := event as InputEventKey
			var kp: Key = ek_p.physical_keycode if ek_p.physical_keycode else ek_p.keycode
			if ek_p.pressed and not ek_p.echo:
				if kp == KEY_ESCAPE: pause_game(false)
				elif kp == KEY_F6: pause_game(false); cs_mode._set_map_picker(true)
				elif kp == KEY_Q: on_cs_standalone_leave()
			get_viewport().set_input_as_handled()
			return
		if event is InputEventMouseMotion:
			_pause_hover_dirty = true
			return
		var click_pos := Vector2(-999.0, -999.0)
		if event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
			click_pos = (event as InputEventScreenTouch).position
		elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			click_pos = (event as InputEventMouseButton).position
		if click_pos.x > -100.0:
			var act := hud.handle_pause_click(click_pos)
			if act == "resume": pause_game(false)
			elif act == "maps": pause_game(false); cs_mode._set_map_picker(true)
			elif act == "quit": on_cs_standalone_leave()
			get_viewport().set_input_as_handled()
		return
	if is_instance_valid(mobile_hud) and mobile_hud.is_enabled() and mobile_hud.handle_input(event):
		get_viewport().set_input_as_handled()
		return
	if _route_core_input(event):
		get_viewport().set_input_as_handled()


func _route_core_input(event: InputEvent) -> bool:
	if event is InputEventKey:
		var ek := event as InputEventKey
		var k: Key = ek.physical_keycode if ek.physical_keycode else ek.keycode
		if ek.pressed: keys[k] = true
		else: keys.erase(k)
	if cs_mode and cs_mode.active and cs_mode.handle_input(event):
		return true
	return false


func is_mobile_ui() -> bool:
	return mobile_ui


func switch(to: int) -> void:
	var was_play := mode == Mode.PLAY
	mode = to
	if was_play and to != Mode.PLAY:
		release_controls()
	if is_instance_valid(mobile_hud):
		mobile_hud.visible = (mode == Mode.PLAY) and mobile_hud.is_enabled()
	if not headless_test:
		var want_vis := (mode != Mode.PLAY) or is_mobile_ui() or (cs_mode != null and cs_mode.wants_visible_cursor())
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if want_vis else Input.MOUSE_MODE_CAPTURED
	if is_instance_valid(hud):
		hud.queue_redraw()


func pause_game(p: bool) -> void:
	release_controls()
	if is_instance_valid(mobile_hud):
		mobile_hud.visible = (not p) and mobile_hud.is_enabled()
	switch(Mode.PAUSE if p else Mode.PLAY)


func notify(msg: String, dur := 2.4) -> void:
	notice = msg
	notice_time = dur
	if is_instance_valid(hud):
		hud.queue_redraw()


func save() -> void:
	if progress and not headless_test:
		progress.save()


func preferences_path() -> String:
	return progress.path.get_basename() + "-settings.cfg"


func save_preferences() -> bool:
	settings_saved = preferences_error == OK and ProgressMod.save_config(preferences, preferences_path()) == OK
	return settings_saved


func load_preferences() -> void:
	var fields := ["reduced_motion", "muted", "performance", "sensitivity", "bgm_volume", "sfx_volume"]
	preferences_error = ProgressMod.load_config(preferences, preferences_path(), {"options": fields, "mobile": PlatDrawer.MOBILE_PREF_KEYS, "cs": CSMatchMeta.CS_PREF_KEYS})
	settings_saved = preferences_error == OK
	if not settings_saved:
		return
	var level: Variant = preferences.get_value("options", "sensitivity", 11)
	if level is int:
		sensitivity = clampi(level, 4, 24) / 4000.0
	var muted_v: Variant = preferences.get_value("options", "muted", false)
	if muted_v is bool and sound:
		sound.muted = muted_v or DisplayServer.get_name() == "headless"
	var bgm_v: Variant = preferences.get_value("options", "bgm_volume", 1.0)
	var sfx_v: Variant = preferences.get_value("options", "sfx_volume", 1.0)
	if (bgm_v is float or bgm_v is int) and sound: sound.bgm_volume = clampf(float(bgm_v), 0.0, 1.25)
	if (sfx_v is float or sfx_v is int) and sound: sound.sfx_volume = clampf(float(sfx_v), 0.0, 1.25)
	if cs_mode:
		CSMatchMeta.load_cs_prefs(cs_mode, preferences)


func apply_mobile_perf_prefs(f_idx: int, rs_idx: int) -> void:
	fps_cap_idx = clampi(f_idx, 0, FPS_CAPS.size() - 1)
	render_scale_idx = clampi(rs_idx, -1, RENDER_SCALES.size() - 1)
	if OS.has_feature("mobile") or is_mobile_ui():
		Engine.max_fps = int(FPS_CAPS[fps_cap_idx])
	if get_viewport():
		get_viewport().scaling_3d_scale = float(RENDER_SCALES[render_scale_idx]) if render_scale_idx >= 0 else 1.0


func in_safe_interior() -> bool:
	return false


func can_light() -> int:
	return -1


func on_cs_standalone_leave() -> void:
	if cs_net and cs_net.is_active():
		cs_net.close_room()
	save()
	if not headless_test:
		get_tree().quit(0)
