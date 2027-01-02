class_name DressUpMain
extends Node3D

## Layer 3 Master Controller for 《星梦换装乐园 · Starlight Dress-Up》
## Orchestrates Layer 1 core/ contracts and modular Layer 3 subsystems (<= 550 LOC).

const ToysCls := preload("res://games/dress_up/dress_up_toys.gd")
const SessionCls := preload("res://games/dress_up/dress_up_session.gd")
const RhythmCls := preload("res://games/dress_up/dress_up_rhythm.gd")
const InputCls := preload("res://games/dress_up/dress_up_input.gd")
const PlayCtrlCls := preload("res://games/dress_up/dress_up_play_controller.gd")

const JUMP_SPEED := 9.8
const DOUBLE_JUMP_SPEED := 9.4

var headless_test := false
var in_wardrobe := true
var dancing := false
var contracts_verified := false

var catalog := DressUpCatalog.new()
var session := SessionCls.new()
var selection := {}
var mode_ctrl: CoreModeStateController = null

var world: DressUpWorld = null
var avatar: DressUpAvatar = null
var audio: DressUpAudio = null
var toys: ToysCls = null
var rhythm: RhythmCls = null
var ui: DressUpUI = null
var camera: Camera3D = null
var _drop_shadow: MeshInstance3D = null
var _warmup := PlatformWarmupOverlay.new()
var _warmup_canvas: Node2D = null
var _input_ctl := InputCls.new()
var _play_ctl := PlayCtrlCls.new()

# Movement & Jump state
var pos_xz := Vector2.ZERO
var alt_y := DressUpWorld.STAGE_TOP_Y
var vel_xz := Vector2.ZERO
var vel_y := 0.0
var grounded := true
var air_jumps_left := 1
var coyote_t := 0.0
var jump_buf_t := 0.0
var hero_yaw := 0.0
var _double_spin_t := 0.0

# Camera & Touch Input state
var preview_yaw := PI - 0.26
var wardrobe_zoom := 1.0
var wardrobe_closeup_mode := -1 # -1=auto, 0=full, 1=closeup
var cam_yaw := 0.0
var cam_pitch := 0.24
var _drag_orbit := false
var joy_vec := Vector2.ZERO
var joy_anchor := Vector2(-1.0, -1.0)
var _joy_active := false
var _joy_touch_idx := -1
var _orbit_touch_idx := -1
var _scroll_touch_idx := -1
var _touch_pts := {}
var _pinch_prev_dist := -1.0
var touch_ui_active := false
var _emu_touch_until_ms := 0
var _last_haptic_ms := 0
var _tap_target_xz := Vector2.ZERO
var _has_tap_target := false
var _tap_stall_t := 0.0
var _tap_prev_dist := 999.0
var _press_pos := Vector2.ZERO
var _pending_touch_hit: Dictionary = {}
var _scroll_touch_moved := false
var bubble_text := ""
var bubble_timer := 0.0
var polaroid_tex: ImageTexture = null
var polaroid_timer := 0.0
var polaroid_modal := false
var polaroid_frame_idx := 0
var polaroid_album: Array[Dictionary] = []
var showtime_t := 0.0
var showtime_rating := {}
var mood_preset := 0
var _arch_burst_done := {}
var _keys := {}
var _clock := 0.0
var _rng := RandomNumberGenerator.new()

const SELECT_KEY_MAP := {
	"char": "char_idx",
	"hairstyle": "hairstyle_idx",
	"outfit": "outfit_idx",
	"hair_acc": "hair_acc_idx",
	"palette": "palette_idx",
	"hair_color": "hair_color_idx",
	"eye_color": "eye_color_idx",
	"wing": "wing_idx",
	"prop": "prop_idx",
}


static func create_platform_mode(cbs: Dictionary = {}) -> PlatformGameMode:
	var mode := PlatformGameMode.new("starlight_dressup", "星梦换装乐园", "dress_up", false)
	mode.bind_callbacks(cbs)
	return mode


func _ready() -> void:
	_rng.randomize()
	var args := OS.get_cmdline_user_args()
	if DisplayServer.get_name() == "headless" or "--headless-test" in args:
		headless_test = true
	if OS.has_feature("mobile"):
		touch_ui_active = true
	_play_ctl.reset_perf(OS.has_feature("mobile"))

	contracts_verified = catalog.load_and_validate()
	session.persist_enabled = not headless_test
	session.load_slots()
	selection = session.restore_profile(catalog, catalog.default_selection())
	_init_state_controller()

	world = DressUpWorld.new(); world.name = "DressUpWorld"; add_child(world)
	world.build()
	avatar = DressUpAvatar.new(); avatar.name = "DressUpAvatar"; add_child(avatar)
	avatar.apply_selection(catalog, selection)
	avatar.set_mood_preset(mood_preset)
	avatar.position = Vector3(0.0, DressUpWorld.STAGE_TOP_Y, 0.0)
	avatar.rotation.y = preview_yaw
	audio = DressUpAudio.new(); audio.name = "DressUpAudio"; add_child(audio)
	toys = ToysCls.new(); toys.name = "DressUpToys"; add_child(toys)
	toys.build(world, audio)
	toys.set_pet_type(session.saved_pet_type(), true)
	rhythm = RhythmCls.new()
	_sync_toy_palette()

	camera = Camera3D.new()
	camera.name = "DressUpCamera"
	camera.fov = 40.0
	camera.near = 0.12
	camera.far = 280.0
	camera.current = true
	add_child(camera)

	_drop_shadow = MeshInstance3D.new()
	_drop_shadow.name = "HeroDropShadow"
	var sh_plane := PlaneMesh.new()
	sh_plane.size = Vector2(1.06, 1.06)
	_drop_shadow.mesh = sh_plane
	_drop_shadow.material_override = DressUpWorld.build_soft_shadow_material()
	_drop_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_drop_shadow)

	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	ui = DressUpUI.new()
	ui.name = "DressUpUI"
	ui.game = self
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(ui)

	_warmup_canvas = Node2D.new()
	_warmup_canvas.draw.connect(_draw_warmup)
	layer.add_child(_warmup_canvas)
	if not headless_test:
		_warmup.trigger("正在点亮星梦换装乐园...", 0.72)

	_snap_wardrobe_camera(0.0)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if audio != null: audio.set_app_paused(true)
	elif what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		if audio != null: audio.set_app_paused(false)


func _exit_tree() -> void:
	DressUpAvatar.clear_caches(); DressUpWorld.clear_caches()


func _draw_warmup() -> void:
	if not _warmup.is_active() or ui == null:
		return
	var vs := get_viewport().get_visible_rect().size
	var prog := clampf(1.0 - _warmup.remaining / maxf(0.01, _warmup.total), 0.0, 1.0)
	var fade := 1.0 if prog < 0.72 else clampf(1.0 - (prog - 0.72) / 0.28, 0.0, 1.0)
	var alpha := fade * fade * (3.0 - 2.0 * fade)
	# Full-screen warm pastel curtain prevents 3D shader/terrain compile flicker on Frame 0!
	_warmup_canvas.draw_rect(Rect2(Vector2.ZERO, vs), Color(0.996, 0.962, 0.985, 0.99 * alpha))
	var bw := minf(340.0, vs.x - 48.0)
	var r := Rect2(vs.x * 0.5 - bw * 0.5, vs.y * 0.5 - 30.0, bw, 56.0)
	var box := StyleBoxFlat.new()
	box.bg_color = Color(DressUpUI.COL_CREAM, alpha)
	box.border_color = Color(DressUpUI.COL_PINK, alpha)
	box.set_border_width_all(2); box.set_corner_radius_all(24)
	_warmup_canvas.draw_style_box(box, r)
	var fnt := ThemeDB.fallback_font
	var msg := "✨ 正在为小可爱铺好星梦花路..."
	_warmup_canvas.draw_string(fnt, Vector2(r.get_center().x - fnt.get_string_size(msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x * 0.5, r.position.y + 34.0), msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(DressUpUI.COL_PINK_DEEP, alpha))


func _init_state_controller() -> void:
	mode_ctrl = session.build_state_controller(self)
	contracts_verified = contracts_verified and mode_ctrl.is_valid()


func _reset_input_state() -> void:
	joy_vec = Vector2.ZERO; joy_anchor = Vector2(-1.0, -1.0); _joy_active = false
	_joy_touch_idx = -1; _orbit_touch_idx = -1; _scroll_touch_idx = -1; _touch_pts.clear()
	_pinch_prev_dist = -1.0; _has_tap_target = false; _pending_touch_hit = {}; _scroll_touch_moved = false


func enter_wardrobe() -> void:
	if in_wardrobe: return
	set_dancing(false); in_wardrobe = true
	if mode_ctrl != null: mode_ctrl.dispatch("enter_wardrobe")
	pos_xz = Vector2.ZERO; alt_y = DressUpWorld.STAGE_TOP_Y; vel_xz = Vector2.ZERO; vel_y = 0.0; grounded = true
	preview_yaw = PI - 0.26; _reset_input_state(); wardrobe_closeup_mode = -1
	if avatar != null: avatar.position = Vector3(0.0, DressUpWorld.STAGE_TOP_Y, 0.0); avatar.rotation.y = preview_yaw
	_snap_wardrobe_camera(0.0); bubble_timer = 0.0; polaroid_modal = false
	if ui != null: ui.clear_toast()
	if audio != null: audio.play("du_chime")
	ui.queue_redraw()


func exit_wardrobe_to_play() -> void:
	if not in_wardrobe: return
	set_dancing(false); in_wardrobe = false; polaroid_modal = false
	if mode_ctrl != null: mode_ctrl.dispatch("exit_wardrobe")
	pos_xz = Vector2.ZERO; alt_y = DressUpWorld.STAGE_TOP_Y; vel_xz = Vector2.ZERO; vel_y = 0.0; grounded = true; air_jumps_left = 1
	hero_yaw = 0.0; cam_yaw = 0.0; cam_pitch = 0.22; _reset_input_state(); _arch_burst_done.clear()
	if ui != null: ui.panel_scroll_y = 0.0
	if audio != null: audio.play("du_fanfare")
	ui.show_toast("好漂亮！拖左拇指摇杆或点草地跑起来！" if touch_ui_active else "好漂亮！拖左下角圆盘跑起来，或点草地走过去吧！", DressUpUI.COL_PINK, 2.8)
	show_speech_bubble("✨ 出发去游乐园咯！", 2.2)
	ui.queue_redraw()


func _haptic(dur_ms := 10) -> void:
	if headless_test or not OS.has_feature("mobile"):
		return
	var now_ms := Time.get_ticks_msec()
	if now_ms - _last_haptic_ms < 38:
		return
	_last_haptic_ms = now_ms
	Input.vibrate_handheld(dur_ms)


func show_speech_bubble(msg: String, dur := 2.4) -> void:
	bubble_text = msg
	bubble_timer = dur


func _sync_toy_palette() -> void:
	if toys == null or catalog == null or catalog.palettes.is_empty():
		return
	var pi := clampi(int(selection.get("palette_idx", 0)), 0, catalog.palettes.size() - 1)
	toys.sync_pet_palette(catalog.palettes[pi])


func _try_pet_avatar(screen_pos: Vector2) -> bool:
	return _input_ctl.try_pet_avatar(self, screen_pos)


func persist_progress() -> void:
	if session != null:
		session.save_profile(catalog, selection, toys.pet_type if toys != null else 0)


func set_mood_preset(idx: int) -> void:
	mood_preset = posmod(idx, 4)
	if avatar != null:
		avatar.set_mood_preset(mood_preset)
	var mnames := ["甜美微笑 😊", "俏皮 Wink 😉", "星星闪眼 🤩", "欢唱可爱 🎵"]
	if ui != null:
		ui.show_toast("切换表情：" + mnames[mood_preset], DressUpUI.COL_PINK, 1.5)
		ui.queue_redraw()


func open_mystery_box() -> void:
	var gacha_pick := {}
	if catalog.star_bank >= 5:
		gacha_pick = catalog.unlock_random_reward(_rng)
		if not gacha_pick.is_empty():
			catalog.star_bank -= 5
	selection = catalog.randomize_selection(_rng, false, int(selection.get("char_idx", 0)), true)
	if not gacha_pick.is_empty():
		selection[String(gacha_pick["key"])] = int(gacha_pick["idx"])
	if int(selection.get("hair_acc_idx", 0)) == 0:
		selection["hair_acc_idx"] = 1
	if int(selection.get("wing_idx", 0)) == 0:
		selection["wing_idx"] = _rng.randi_range(1, maxi(1, catalog.back_wings.size() - 1))
	if avatar != null:
		avatar.apply_selection(catalog, selection)
		avatar.trigger_twirl()
	if toys != null:
		toys.outfit_changes += 1
		toys.trigger_pet_celebrate()
		_sync_toy_palette()
	if world != null and avatar != null:
		world.spawn_magic_transform(avatar.position)
		world.trigger_deer_reaction()
	if audio != null: audio.play("du_transform")
	_haptic(16)
	if ui != null:
		var o_name := String(catalog.outfits[clampi(int(selection.get("outfit_idx", 0)), 0, catalog.outfits.size() - 1)].get("name", ""))
		ui.show_toast(("🎁 花费 5⭐ 拆出珍藏新品：%s！✨" % o_name) if not gacha_pick.is_empty() else ("🎁 随机魔法换装：%s！（攒满 5⭐ 可抽珍藏盲盒）" % o_name), DressUpUI.COL_GOLD if not gacha_pick.is_empty() else DressUpUI.COL_PINK, 2.8)
	_check_wish_progress()
	persist_progress()
	if ui != null: ui.queue_redraw()
	show_speech_bubble("🎁 哇！闪耀魔法大变身！✨", 2.6)


func apply_preset_look(idx: int) -> void:
	selection = catalog.apply_preset(selection, idx)
	if avatar != null:
		avatar.apply_selection(catalog, selection)
		avatar.trigger_twirl()
	if toys != null:
		toys.outfit_changes += 1
		toys.trigger_pet_celebrate()
		_sync_toy_palette()
	if world != null and avatar != null:
		world.spawn_magic_transform(avatar.position)
		world.trigger_deer_reaction()
	if audio != null: audio.play("du_sparkle")
	if idx >= 0 and idx < catalog.presets.size() and ui != null:
		var pname := String(catalog.presets[idx].get("name", ""))
		ui.show_toast("换上一键套装：" + pname + " ✨", DressUpUI.COL_PINK)
		show_speech_bubble("好喜欢" + pname + "！✨", 2.4)
	_check_wish_progress()
	if ui != null: ui.queue_redraw()


func spin_stage(dir: float) -> void:
	preview_yaw = wrapf(preview_yaw + dir * PI * 0.25, -PI, PI)
	if audio != null: audio.play("du_tap")


func toggle_wardrobe_closeup() -> void:
	wardrobe_closeup_mode = 0 if wardrobe_closeup_mode == 1 else 1
	if audio != null: audio.play("du_tap")
	if ui != null: ui.queue_redraw()


func trigger_magic_burst() -> void:
	if avatar != null: avatar.trigger_twirl()
	if toys != null:
		toys.trigger_pet_celebrate()
		if not in_wardrobe and avatar != null:
			var pop_n: int = toys.cast_magic_wave(avatar.position)
			if pop_n > 0 and ui != null:
				ui.show_toast("✨ 魔法冲击波戳破 %d 个泡泡！🫧" % pop_n, DressUpUI.COL_LILAC, 1.8)
	if world != null and avatar != null:
		world.spawn_magic_transform(avatar.position)
		world.trigger_deer_reaction()
	if audio != null: audio.play("du_transform")
	show_speech_bubble("✨ 魔法闪耀变身秀！", 2.2)


func set_dancing(on: bool) -> void:
	dancing = on
	if audio != null: audio.set_bgm_mode(on)
	if avatar != null:
		if audio != null: avatar.dance_bpm = audio.current_song_bpm()
		avatar.set_dancing(on)
	if toys != null: toys.set_dancing(on)
	if on:
		_haptic(14)
		if world != null and avatar != null: world.spawn_magic_transform(avatar.position)
		if not in_wardrobe and rhythm != null:
			vel_xz = Vector2.ZERO; _has_tap_target = false
			if absf(wrapf(cam_yaw - hero_yaw, -PI, PI)) < 0.7: cam_yaw = wrapf(hero_yaw + PI * 0.88, -PI, PI)
			rhythm.start(true, audio)
			bubble_timer = 0.0
			if ui != null: ui.clear_toast()
		else:
			if ui != null: ui.show_toast("♪ %s · 小可爱开心跳舞中～ ★" % (audio.current_song_name() if audio != null else "偶像舞曲"), DressUpUI.COL_PINK, 2.6)
			show_speech_bubble("♪ 啦啦啦~ 一起跳舞吧！ ♪", 2.6)
	else:
		if rhythm != null and rhythm.active:
			var sum: Dictionary = rhythm.build_summary()
			rhythm.stop(world)
			if not sum.is_empty():
				catalog.star_bank += int(sum.get("bonus", 0))
				if ui != null: ui.show_toast(String(sum["msg"]), DressUpUI.COL_GOLD, 3.2)
		elif rhythm != null:
			rhythm.stop(world)
		if ui != null: ui.queue_redraw()


func trigger_twirl_action() -> void:
	if dancing: set_dancing(false)
	if not in_wardrobe and not grounded:
		trigger_jump(); return
	if mode_ctrl != null:
		if mode_ctrl.state() == "TWIRL": mode_ctrl.dispatch("stop")
		mode_ctrl.dispatch("twirl")


func _celebrate_look(sfx: String, toast_msg: String, col: Color, bubble := "") -> void:
	if avatar != null: avatar.trigger_twirl()
	if world != null and avatar != null: world.spawn_magic_transform(avatar.position)
	if audio != null: audio.play(sfx)
	if ui != null and not toast_msg.is_empty(): ui.show_toast(toast_msg, col)
	if not bubble.is_empty(): show_speech_bubble(bubble, 2.4)
	if ui != null: ui.queue_redraw()


func replay_star_hunt() -> void:
	if world != null: world.reset_stars()
	_celebrate_look("du_fanfare", "星星糖重新藏好啦！再去寻找吧！ ✨", DressUpUI.COL_GOLD, "✨ 再次出发收集星星！")


func set_wardrobe_option(key: String, idx: int) -> void:
	selection[key] = idx
	if avatar != null:
		avatar.apply_selection(catalog, selection)
		if key in ["hair_acc_idx", "hairstyle_idx", "eye_color_idx", "hair_color_idx"]: avatar.trigger_head_nod()
		else: avatar.trigger_happy_bounce()
	if toys != null:
		toys.outfit_changes += 1
		if key == "palette_idx": _sync_toy_palette()
		toys.trigger_pet_hop()
	if world != null and avatar != null:
		world.spawn_sparkles(avatar.position + Vector3.UP * 0.45, "ffd86b" if key == "hair_acc_idx" else "ff9ec8", 10, 0.72)
		world.trigger_deer_reaction()
	if audio != null:
		audio.play("du_chime" if key in ["hair_acc_idx", "hairstyle_idx"] else ("du_sparkle" if key in ["outfit_idx", "char_idx"] else "du_tap"))
	var desc: Dictionary = session.describe_change(catalog, key, idx)
	if ui != null and not desc.is_empty():
		ui.show_toast(String(desc.get("toast", "")), Color(String(desc.get("col", "ff6fa5"))))
		if desc.has("bubble"): show_speech_bubble(String(desc["bubble"]), float(desc.get("dur", 1.8)))
	_check_wish_progress()
	persist_progress()
	if ui != null: ui.queue_redraw()


func _check_wish_progress() -> void:
	var wish_res: Dictionary = session.check_wish_fulfilled(selection)
	if wish_res.is_empty(): return
	var rw := int(wish_res.get("reward", 4))
	catalog.star_bank += rw
	persist_progress()
	if toys != null: toys.trigger_pet_celebrate()
	_haptic(18)
	_celebrate_look("du_transform", "🌟 达成心愿！⭐+%d！下一轮新心愿来啦！" % rw, DressUpUI.COL_GOLD, "🎉 心愿完成 ⭐+%d！" % rw)


func _jump_to_wish_tab() -> void:
	if session == null or ui == null: return
	var rule := String(session.current_wish().get("rule", ""))
	match rule:
		"crown_or_bunny": ui.active_tab = 2
		"gown_wings": ui.active_tab = 1 if int(selection.get("outfit_idx", 0)) not in [0, 2] else 5
		"idol_twin": ui.active_tab = 4 if int(selection.get("hairstyle_idx", 0)) != 1 else 1
		"candy_prop": ui.active_tab = 3 if int(selection.get("palette_idx", 0)) not in [0, 2, 3] else 5
		"hair_eye_dye": ui.active_tab = 4
	ui.panel_scroll_y = 0.0
	wardrobe_closeup_mode = -1
	if audio != null: audio.play("du_tap")
	ui.show_toast("✨ 已打开心愿对应的装扮分类！", DressUpUI.COL_GOLD, 1.8)
	ui.queue_redraw()


func save_custom_slot(slot_i: int) -> void:
	var oc := clampi(int(selection.get("outfit_idx", 0)), 0, maxi(0, catalog.outfits.size() - 1))
	var tag := String(catalog.outfits[oc].get("tag", "套装%d" % (slot_i + 1))) if not catalog.outfits.is_empty() else "搭配"
	session.save_slot(slot_i, selection, tag)
	if audio != null: audio.play("du_sparkle")
	_haptic(12)
	if ui != null:
		ui.show_toast("💾 已把【%s】存进我的衣柜 %d！" % [tag, slot_i + 1], DressUpUI.COL_PINK, 2.2)
		ui.queue_redraw()


func load_custom_slot(slot_i: int) -> void:
	if not session.has_slot(slot_i):
		save_custom_slot(slot_i); return
	selection = session.get_slot_sel(slot_i)
	if avatar != null: avatar.apply_selection(catalog, selection)
	if toys != null:
		toys.trigger_pet_celebrate(); _sync_toy_palette()
	_celebrate_look("du_sparkle", "✨ 换回我保存的搭配 %d！" % (slot_i + 1), DressUpUI.COL_LILAC)


func randomize_look() -> void:
	selection = catalog.randomize_selection(_rng, false, int(selection.get("char_idx", 0)), true)
	if avatar != null: avatar.apply_selection(catalog, selection)
	_check_wish_progress()
	_celebrate_look("du_sparkle", "随机星梦搭配完成！超可爱！", DressUpUI.COL_LILAC)


func trigger_jump() -> void:
	if in_wardrobe: return
	if dancing: set_dancing(false)
	jump_buf_t = 0.16
	_try_consume_jump()


func _try_consume_jump() -> bool:
	if jump_buf_t <= 0.0: return false
	if grounded or coyote_t > 0.0:
		_haptic(12); vel_y = JUMP_SPEED; grounded = false; coyote_t = 0.0; jump_buf_t = 0.0; air_jumps_left = 1
		if mode_ctrl != null: mode_ctrl.dispatch("jump")
		return true
	if air_jumps_left > 0:
		vel_y = DOUBLE_JUMP_SPEED; air_jumps_left -= 1; jump_buf_t = 0.0
		if mode_ctrl != null: mode_ctrl.dispatch("jump")
		return true
	return false


func start_runway_show() -> void:
	showtime_t = 2.8
	showtime_rating = catalog.rate_look(selection, true)
	var pts := int(showtime_rating.get("score", 74))
	if pts >= 90:
		catalog.star_bank += 1
	persist_progress()
	if avatar != null: avatar.trigger_twirl()
	if toys != null: toys.trigger_pet_celebrate()
	if world != null and avatar != null:
		world.spawn_magic_transform(avatar.position)
		world.trigger_deer_reaction()
	if audio != null: audio.play("du_transform")
	_haptic(16)
	var grade := String(showtime_rating.get("grade", "SSS"))
	var title := String(showtime_rating.get("title", "梦幻小公主"))
	if ui != null:
		ui.show_toast("✨ T台走秀评价：【%s】%s！%s" % [grade, title, " ⭐+1" if pts >= 90 else ""], DressUpUI.COL_GOLD, 2.8)
		ui.queue_redraw()
	show_speech_bubble("✨ %s %s" % [grade, title], 2.6)


func _try_select_wardrobe(act: String, idx: int) -> void:
	var sel_key := String(SELECT_KEY_MAP.get(act, ""))
	if sel_key.is_empty(): return
	if not catalog.is_unlocked(sel_key, idx):
		var res := catalog.try_unlock(sel_key, idx, true)
		if not bool(res.get("ok", false)):
			if audio != null: audio.play("du_tap")
			_haptic(6)
			if ui != null:
				ui.show_toast("⭐ 还差 %d 颗星星糖！点击上方兔子心愿或去草地收集～" % int(res.get("need", 1)), DressUpUI.COL_GOLD, 2.5)
			return
		if world != null and avatar != null: world.spawn_magic_transform(avatar.position)
		if audio != null: audio.play("du_transform")
		_haptic(16)
		if ui != null:
			ui.show_toast("🔓 花费 %d⭐ 解锁新宝贝！好闪耀！✨" % int(res.get("cost", 0)), DressUpUI.COL_GOLD, 2.5)
	set_wardrobe_option(sel_key, idx)


func _handle_ui_action(hit: Dictionary) -> void:
	var act := String(hit.get("action", ""))
	var idx := int(hit.get("idx", 0))
	if ui != null: ui.pulse_card(act, idx)
	if SELECT_KEY_MAP.has(act):
		_try_select_wardrobe(act, idx); return
	match act:
		"tab":
			ui.active_tab = idx; ui.panel_scroll_y = 0.0; wardrobe_closeup_mode = -1
			if audio != null: audio.play("du_tap")
			_haptic(8); ui.queue_redraw()
		"preset":
			_haptic(12); apply_preset_look(idx)
		"mystery_box": open_mystery_box()
		"runway_show": start_runway_show()
		"wish_jump": _jump_to_wish_tab()
		"stage_mood": set_mood_preset(idx)
		"pet_select":
			if toys != null:
				toys.set_pet_type(idx)
				if audio != null: audio.play("du_pet_kitty" if idx == 2 else ("du_pet_bunny" if idx == 0 else "du_chime"))
				_haptic(10)
				if ui != null:
					var pnames := ["云朵垂耳兔", "星月小精灵", "草莓布丁猫"]
					ui.show_toast("🐾 带上小可爱：" + pnames[idx % pnames.size()], DressUpUI.COL_PINK, 2.0)
					ui.queue_redraw()
		"slot_use": load_custom_slot(idx)
		"slot_save": save_custom_slot(idx)
		"random": randomize_look()
		"dance", "play_dance": set_dancing(not dancing)
		"twirl": trigger_twirl_action()
		"wave":
			if dancing: set_dancing(false)
			if mode_ctrl != null: mode_ctrl.dispatch("pose")
		"spin_left": spin_stage(-1.0)
		"spin_right": spin_stage(1.0)
		"toggle_closeup": toggle_wardrobe_closeup()
		"magic_burst": trigger_magic_burst()
		"replay_stars": replay_star_hunt()
		"go_play": exit_wardrobe_to_play()
		"open_wardrobe": enter_wardrobe()
		"sky":
			if world != null:
				world.apply_sky_mood(world.sky_mood + 1)
				if audio != null: audio.play("du_chime")
				ui.queue_redraw()
		"mute":
			if audio != null:
				if audio.toggle_mute() and dancing: set_dancing(false)
				ui.queue_redraw()
		"photo": _take_photo()
		"photo_retake": polaroid_modal = false; _take_photo()
		"photo_frame": polaroid_frame_idx = idx % 3; ui.queue_redraw()
		"photo_slot":
			if idx >= 0 and idx < polaroid_album.size():
				polaroid_tex = polaroid_album[idx]["tex"]
				polaroid_frame_idx = int(polaroid_album[idx]["frame"])
				ui.queue_redraw()
		"photo_close": polaroid_modal = false; ui.queue_redraw()
		"play_jump": trigger_jump()
		"play_twirl": trigger_twirl_action()
		"play_wave":
			if dancing: set_dancing(false)
			if mode_ctrl != null: mode_ctrl.dispatch("pose")
		"rhythm_lane":
			if rhythm != null: rhythm.hit_lane(idx, avatar, toys, world, audio, catalog, ui, self)
		"rhythm_song":
			if audio != null and rhythm != null:
				audio.cycle_dance_track()
				if avatar != null: avatar.dance_bpm = audio.current_song_bpm()
				rhythm.start(false, audio)
				if world != null and avatar != null: world.spawn_magic_transform(avatar.position)
				ui.show_toast("♪ 切换舞曲：《%s》 (%d BPM)" % [audio.current_song_name(), int(audio.current_song_bpm())], DressUpUI.COL_PINK, 2.0)
				ui.queue_redraw()
		"rhythm_showtime":
			if rhythm != null: rhythm.trigger_showtime_action(avatar, toys, world, audio, catalog, ui, self)
		"rhythm_diff":
			if rhythm != null:
				var df: int = rhythm.toggle_difficulty()
				ui.show_toast("♪ 音游难度：" + ("劲乐挑战 ★" if df == 1 else "甜心入门 🌸"), DressUpUI.COL_PINK, 1.8)
				ui.queue_redraw()
		"rhythm_replay":
			if rhythm != null:
				rhythm.start(true, audio)
				ui.queue_redraw()
		"rhythm_summary_play", "rhythm_exit":
			set_dancing(false)


func _take_photo() -> void:
	if audio != null: audio.play("du_star")
	if is_inside_tree() and get_viewport() != null and not headless_test:
		var prev_ui := ui.visible if ui != null else true
		if ui != null: ui.visible = false
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		if ui != null: ui.visible = prev_ui
		var stamp := Time.get_datetime_string_from_system().replace(":", "-")
		img.save_png("user://starlight_dressup_%s.png" % stamp)
		var thumb := img.duplicate() as Image
		var tw := 280
		var th := clampi(roundi(float(tw) * float(img.get_height()) / maxf(1.0, float(img.get_width()))), 158, 480)
		thumb.resize(tw, th, Image.INTERPOLATE_BILINEAR)
		polaroid_tex = ImageTexture.create_from_image(thumb)
		var rate: Dictionary = catalog.rate_look(selection)
		polaroid_album.push_front({"tex": polaroid_tex, "frame": polaroid_frame_idx, "grade": String(rate.get("grade", "SSS"))})
		if polaroid_album.size() > 4:
			polaroid_album.resize(4)
		polaroid_modal = true
		polaroid_timer = 0.0
		ui.show_toast("📸 纯净拍立得已收入相册！", DressUpUI.COL_GOLD, 2.2)
		ui.queue_redraw()
	elif headless_test:
		var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
		img.fill(Color("ffe6f4"))
		polaroid_tex = ImageTexture.create_from_image(img)
		polaroid_album.push_front({"tex": polaroid_tex, "frame": polaroid_frame_idx, "grade": "SSS"})
		if polaroid_album.size() > 4: polaroid_album.resize(4)
		polaroid_modal = true
		if ui != null: ui.queue_redraw()


func _update_joy_from_pos(pos: Vector2) -> void:
	_input_ctl.update_joy_from_pos(self, pos)


func _raycast_play_target(screen_pos: Vector2) -> bool:
	return _input_ctl.raycast_play_target(self, screen_pos)


func _input(event: InputEvent) -> void:
	_input_ctl.handle_input(self, event)


func _physics_process(dt: float) -> void:
	_clock += dt
	_play_ctl.tick_perf(dt, self)
	if bubble_timer > 0.0: bubble_timer = maxf(0.0, bubble_timer - dt)
	if polaroid_timer > 0.0: polaroid_timer = maxf(0.0, polaroid_timer - dt)
	if showtime_t > 0.0:
		showtime_t = maxf(0.0, showtime_t - dt)
		if showtime_t > 0.9 and showtime_t < 1.05 and avatar != null and avatar._wave_t <= 0.05:
			avatar.trigger_wave()
	if _warmup.tick(dt) and _warmup_canvas != null:
		_warmup_canvas.queue_redraw()
	if ui != null:
		ui.tick(dt)

	if in_wardrobe:
		_step_wardrobe(dt)
		if toys != null and avatar != null:
			toys.tick(dt, true, avatar.position, preview_yaw, true, 0.0)
	else:
		_step_playground(dt)

	if world != null:
		var p_pos := avatar.position if avatar != null else Vector3.ZERO
		world.tick(dt, p_pos)


func _step_wardrobe(dt: float) -> void:
	_play_ctl.step_wardrobe(self, dt)


func _snap_wardrobe_camera(dt: float) -> void:
	_play_ctl.snap_wardrobe_camera(self, dt)


func _input_wish_xz() -> Vector2:
	return _play_ctl.input_wish_xz(self)


func _step_playground(dt: float) -> void:
	_play_ctl.step_playground(self, dt)
